(* Precision closure generated from the local action, not a phi8 coefficient table. *)
ClearAll[nondecreasingTuples,scalarDerivativeMonomials,independentChannelOperators,projectLocalActionOntoOperators,buildHigherDimGreenExtension,jetsToMonomial];

jetsToMonomial[jets_List]:=Times@@(If[#[[2]]==={},#[[1]],ScalarJet[#[[1]],#[[2]]]]&/@jets);

nondecreasingTuples[n_Integer,0]:={{}};
nondecreasingTuples[n_Integer,m_Integer]:=nondecreasingTuples[n,m,1];
nondecreasingTuples[n_Integer,1,start_Integer]:=List/@Range[start,n];
nondecreasingTuples[n_Integer,m_Integer,start_Integer]:=Flatten[Table[Prepend[#,i]&/@nondecreasingTuples[n,m-1,i],{i,start,n}],1];

scalarDerivativeMonomials[fields_List,derivativeOrder_Integer]:=Module[
 {sorted=Sort[fields],n,m,pairs,labels,choices,uniqueFields,monomials,canonical,boxCount,diffCount},
 If[sorted==={}||derivativeOrder<0||OddQ[derivativeOrder],Return[{}]];
 If[derivativeOrder===0,Return[{Times@@sorted}]];
 n=Length[sorted];m=derivativeOrder/2;
 pairs=Flatten[Table[{i,j},{i,1,n},{j,i,n}],1];
 labels=Table[Symbol["FeAmMatch2`GenLorentz`mu"<>ToString[r]],{r,m}];
 uniqueFields=DeleteDuplicates[sorted];
 choices=nondecreasingTuples[Length[pairs],m];
 monomials=Table[Module[{indices=ConstantArray[{},n],a,b},
   Do[{a,b}=pairs[[choice[[r]]]];
    indices[[a]]=Append[indices[[a]],labels[[r]]];
    indices[[b]]=Append[indices[[b]],labels[[r]]],{r,m}];
   Times@@Table[If[indices[[i]]==={},sorted[[i]],ScalarJet[sorted[[i]],indices[[i]]]],{i,n}]],{choice,choices}];
 canonical=DeleteDuplicates[scalarCanonicalAction[{scalarTermData[#,uniqueFields]}]&/@monomials];
 boxCount[expr_]:=Total[Cases[expr,ScalarJet[_,ind_List]:>Count[Values[Counts[ind]],2],{0,Infinity}]];
 diffCount[expr_]:=Length[Cases[expr,_ScalarJet,{0,Infinity}]];
 SortBy[canonical,{-boxCount[#],diffCount[#],ToString[#,InputForm]}&]
];

independentChannelOperators[eft_Association,channel_List,derivativeOrder_Integer,preferred_List:{}]:=Catch[Module[
 {sorted=Sort[channel],candidates,momenta,vertices,variables,powers,rows,selected={},selectedIndices={},selectedRows={},matrix,rank=0,trial,vec},
 candidates=DeleteDuplicates[Join[preferred,scalarDerivativeMonomials[sorted,derivativeOrder]]];
 If[candidates==={},Throw[<|"Operators"->{},"Momenta"->independentExternalMomenta[Length[sorted]],"Variables"->{},"Powers"->{},"Matrix"->{}|>,"FM2TheoryStage"]];
 momenta=independentExternalMomenta[Length[sorted]];
 vertices=Table[canonicalMomentumPolynomial[ScalarLocalVertex[scalarActionTheory[eft,op],sorted,momenta],momenta],{op,candidates}];
 variables=DeleteDuplicates[Cases[vertices,_SP,{0,Infinity}]];
 powers=DeleteDuplicates[Flatten[Table[If[variables==={},{{}},First/@CoefficientRules[v,variables]],{v,vertices}],1]];
 rows=Table[Table[If[variables==={},v,Fold[Coefficient[#1,First[#2],Last[#2]]&,v,Transpose[{variables,p}]]],{p,powers}],{v,vertices}];
 Do[
  vec=rows[[i]];
  If[AllTrue[vec,TrueQ[#===0]&],Continue[]];
  trial=Append[selectedRows,vec];
  If[MatrixRank[trial]>rank,
   rank++;selectedRows=trial;AppendTo[selected,candidates[[i]]];AppendTo[selectedIndices,i]],
  {i,Length[candidates]}];
 matrix=If[selectedRows==={},{},Transpose[selectedRows]];
 <|"Operators"->selected,"Momenta"->momenta,"Variables"->variables,"Powers"->powers,"Matrix"->matrix,"Channel"->sorted,"DerivativeOrder"->derivativeOrder|>
],"FM2TheoryStage"];

projectPolynomialOntoChannelBasis[basis_Association,polynomial_,coefficients_List]:=Catch[Module[
 {variables=basis["Variables"],powers=basis["Powers"],rhs,sol,reconstructed,residual},
 If[basis["Operators"]==={},
  If[Expand[polynomial]=!=0,Throw[fail["HigherDimProjectionCoverage","Residual momentum polynomial has no covering scalar operators."],"FM2TheoryStage"]];
  Throw[<|"Rules"->{},"Values"->{},"Residual"->0|>,"FM2TheoryStage"]];
 rhs=Table[If[variables==={},polynomial,Fold[Coefficient[#1,First[#2],Last[#2]]&,polynomial,Transpose[{variables,p}]]],{p,powers}];
 sol=SolveExactSystem[basis["Matrix"],rhs,coefficients];If[FailureQ[sol],Throw[sol,"FM2TheoryStage"]];
 <|"Rules"->sol["Rules"],"Values"->sol["Values"],"Residual"->0|>
],"FM2TheoryStage"];

homogeneousMomentumSlices[expr_,momenta_List]:=Module[{s=Unique["momDegree"],scaled,rules,byDeg=<||>},
 If[TrueQ[Expand[expr]===0],Return[<||>]];
 scaled=Expand[expr]/.sp_SP:>s^Count[List@@sp,Alternatives@@momenta] sp;
 rules=CoefficientRules[scaled,{s}];
 Do[AssociateTo[byDeg,First[First[r]]->(Lookup[byDeg,First[First[r]],0]+Last[r])],{r,rules}];
 KeySort[Select[byDeg,Expand[#]=!=0&]]
];

(* Extract one-loop higher-dimensional local amplitudes (d_max < d <= d_max+extra,
   n <= d_max) from the already-computed UV one-loop hard amplitudes. *)
extractHigherDimOneLoopResiduals[task_Association,eft_Association,uvRaw_Association,dimLessEqRules_List,extra_Integer]:=Catch[Module[
 {eps=modelSymbol["eps"],knownLocal,residuals=<||>,key,ch,momenta,legs,finite,known,rem,slices},
 If[extra<=0,Throw[<||>,"FM2TheoryStage"]];
 knownLocal=scalarActionTheory[eft,eft["Lagrangian"]/.dimLessEqRules];
 If[FailureQ[knownLocal],Throw[knownLocal,"FM2TheoryStage"]];
 Do[
  ch=uvRaw["Channels"][key];momenta=ch["Momenta"];legs=Length[ch["ExternalFields"]];
  finite=matchingWeightTruncate[Coefficient[Expand[ch["Expression"]],eps,0],task,Most[momenta],legs,extra,Infinity];
  known=canonicalMomentumPolynomial[ScalarLocalVertex[knownLocal,ch["ExternalFields"],momenta],momenta];
  known=matchingWeightTruncate[known,task,Most[momenta],legs,extra,Infinity];
  rem=Expand[finite-known];
  If[rem===0,Continue[]];
  slices=homogeneousMomentumSlices[rem,Most[momenta]];
  Do[
   If[OddQ[deg]||legs+deg<=task["Request"]["MaxDimension"]||legs+deg>task["Request"]["MaxDimension"]+extra,
    Throw[Failure["HigherDimOneLoopDegree",<|"MessageTemplate"->"Unexpected momentum degree in one-loop higher-dimensional residual.","Channel"->ch["ExternalFields"],"Degree"->deg,"Slice"->slices[deg]|>],"FM2TheoryStage"]];
   AssociateTo[residuals,{Sort[ch["ExternalFields"]],deg}->slices[deg]],
   {deg,Keys[slices]}],
  {key,Keys[uvRaw["Channels"]]}];
 residuals
],"FM2TheoryStage"];

(* Construct an extended Green EFT action through conversionDim for n <= maxDim,
   combining tree-level heavy-EOM operators (d <= conversionDim) and one-loop
   higher-dim projections (d <= maxDim + 2*(loops-1)). *)
buildHigherDimGreenExtension[task_Association,treeRules_List,oneLoopResiduals_Association,conversionDim_Integer]:=Catch[Module[
 {eft=task["EFT"],uv=task["UV"],maxDim=task["Request"]["MaxDimension"],h=Lookup[task["Request"],"LoopSymbol",modelSymbol["h"]],
  eliminated,treeAction,treeTerms,highTreeAction,highTreeTerms,treeSectors=<||>,sectors,sector,channel,k,preferred,basis,
  identity,idx=0,coeffs={},parameters,addedOperators={},lag,extraRules={},
  treePoly,onePoly,treeSol,oneSol,momenta,treeLocal,extendedEFT,tVal,oVal},
 parameters=eft["Parameters"];lag=eft["Lagrangian"];
 If[conversionDim<=maxDim,Throw[<|"ExtendedEFT"->eft,"HigherRules"->{},"AddedOperators"->{},"HigherCoefficients"->{},"TreeHigherAction"->0,"OneLoopHigherAction"->0|>,"FM2TheoryStage"]];
 eliminated=classicalHeavyAction[uv,conversionDim];If[FailureQ[eliminated],Throw[eliminated,"FM2TheoryStage"]];
 treeAction=eliminated["Lagrangian"]/.(Reverse/@task["LightFieldMap"]);
 treeAction=scalarFieldDegreeTruncate[treeAction,eft["FieldSymbols"],maxDim];
 treeTerms=ExtractScalarTerms[Join[eft,<|"Lagrangian"->treeAction|>]];If[FailureQ[treeTerms],Throw[treeTerms,"FM2TheoryStage"]];
 (* Cross-check that classical heavy EOM agrees with diagram tree matching at d <= maxDim. *)
 With[{lowTree=Expand[Total[Function[row,row["Coefficient"] jetsToMonomial[row["Jets"]]]/@Select[treeTerms,#["OperatorDimension"]<=maxDim&]]],
       diagTree=Expand[eft["Lagrangian"]/.treeRules]},
  If[scalarLocalRows[eft,Expand[lowTree-diagTree]]=!={},
   Throw[fail["TreeEOMMismatch","Classical heavy-field EOM disagrees with diagram tree matching through MaxDimension."],"FM2TheoryStage"]]];
 highTreeTerms=Select[treeTerms,#["OperatorDimension"]>maxDim&&#["FieldDegree"]<=maxDim&&#["Coefficient"]=!=0&];
 Do[
  sector={Sort[row["Fields"]],row["DerivativeOrder"]};
  AssociateTo[treeSectors,sector->Expand[Lookup[treeSectors,Key[sector],0]+row["Coefficient"] jetsToMonomial[row["Jets"]]]],
  {row,highTreeTerms}];
 sectors=Sort[DeleteDuplicates[Join[Keys[treeSectors],Keys[oneLoopResiduals]]]];
 identity=StringTake[theoryIdentity[{task["Identity"],conversionDim,sectors}],12];
 Do[
  {channel,k}=sector;
  preferred=If[KeyExistsQ[treeSectors,sector],
   DeleteDuplicates[Function[row,jetsToMonomial[row["Jets"]]]/@ExtractScalarTerms[Join[eft,<|"Lagrangian"->treeSectors[sector]|>]]],{}];
  basis=independentChannelOperators[eft,channel,k,preferred];If[FailureQ[basis],Throw[basis,"FM2TheoryStage"]];
  With[{sectorCoeffs=Table[idx++;Symbol["FeAmMatch2`HigherGreen"<>identity<>"`G"<>ToString[idx]],{Length[basis["Operators"]]}]},
   momenta=basis["Momenta"];
   treePoly=If[KeyExistsQ[treeSectors,sector],
    treeLocal=scalarActionTheory[eft,treeSectors[sector]];If[FailureQ[treeLocal],Throw[treeLocal,"FM2TheoryStage"]];
    canonicalMomentumPolynomial[ScalarLocalVertex[treeLocal,channel,momenta],momenta],0];
   onePoly=Lookup[oneLoopResiduals,Key[sector],0];
   treeSol=projectPolynomialOntoChannelBasis[basis,treePoly,sectorCoeffs];If[FailureQ[treeSol],Throw[treeSol,"FM2TheoryStage"]];
   oneSol=projectPolynomialOntoChannelBasis[basis,onePoly,sectorCoeffs];If[FailureQ[oneSol],Throw[oneSol,"FM2TheoryStage"]];
   Do[
    With[{c=sectorCoeffs[[j]],op=basis["Operators"][[j]]},
     tVal=treeSol["Values"][[j]];oVal=oneSol["Values"][[j]];
     If[TrueQ[tVal===0]&&TrueQ[oVal===0],Continue[]];
     AppendTo[coeffs,c];
     AssociateTo[parameters,c-><|"Dimension"->4-(Length[channel]+k),"Value"->1/103|>];
     lag+=c op;
     AppendTo[extraRules,c->Expand[tVal+h oVal]];
     AppendTo[addedOperators,<|"Coefficient"->c,"Operator"->op,"Channel"->channel,"DerivativeOrder"->k,"Dimension"->Length[channel]+k,"TreeValue"->tVal,"OneLoopValue"->oVal|>]],
    {j,Length[sectorCoeffs]}]],
  {sector,sectors}];
 extendedEFT=If[coeffs==={},eft,
  LoadEFTModel[Join[eft,<|"Parameters"->parameters,"WilsonCoefficients"->Join[eft["WilsonCoefficients"],coeffs],"Lagrangian"->lag|>]]];
 If[FailureQ[extendedEFT],Throw[extendedEFT,"FM2TheoryStage"]];
 <|"ExtendedEFT"->extendedEFT,"HigherRules"->extraRules,"AddedOperators"->addedOperators,"HigherCoefficients"->coeffs,
   "TreeHigherAction"->Expand[Total[Values[treeSectors]]],"ConversionDimension"->conversionDim|>
],"FM2TheoryStage"];

BuildAuxiliaryGreenBasis[task_Association,dimension_Integer]:=Catch[Module[
 {eft=task["EFT"],eliminated,action,terms,operators,augmented,parameters,coefficients,lag,candidate,coefficient,trial,response,rank,added={},newTask,tree,identity,i=0},
 If[dimension<task["Request"]["MaxDimension"],Throw[fail["AuxiliaryDimension","Auxiliary precision cannot be shallower than the requested action."],"FM2TheoryStage"]];
 eliminated=classicalHeavyAction[task["UV"],dimension];If[FailureQ[eliminated],Throw[eliminated,"FM2TheoryStage"]];
 action=eliminated["Lagrangian"]/.(Reverse/@task["LightFieldMap"]);terms=ExtractScalarTerms[Join[eft,<|"Lagrangian"->action|>]];If[FailureQ[terms],Throw[terms,"FM2TheoryStage"]];
 operators=DeleteDuplicates[jetsToMonomial[#["Jets"]]&/@Select[terms,#["OperatorDimension"]>task["Request"]["MaxDimension"]&]];
 parameters=eft["Parameters"];coefficients=eft["WilsonCoefficients"];lag=eft["Lagrangian"];
 rank=BuildOperatorResponses[eft]["Rank"];identity=StringTake[theoryIdentity[{task["Identity"],dimension}],12];
 Do[i++;coefficient=Symbol["FeAmMatch2`Auxiliary"<>identity<>"`A"<>ToString[i]];
  candidate=Join[parameters,<|coefficient-><|"Dimension"->4-First[ExtractScalarTerms[Join[eft,<|"Lagrangian"->operator|>]]]["OperatorDimension"],"Value"->1/101|>|>];
  trial=LoadEFTModel[Join[eft,<|"Parameters"->candidate,"WilsonCoefficients"->Append[coefficients,coefficient],"Lagrangian"->lag+coefficient operator|>]];If[FailureQ[trial],Throw[trial,"FM2TheoryStage"]];
  response=BuildOperatorResponses[trial];If[FailureQ[response],Throw[response,"FM2TheoryStage"]];
  If[response["Rank"]>rank,rank=response["Rank"];parameters=candidate;coefficients=Append[coefficients,coefficient];lag+=coefficient operator;AppendTo[added,<|"Coefficient"->coefficient,"Operator"->operator|>]],{operator,operators}];
 augmented=LoadEFTModel[Join[eft,<|"Parameters"->parameters,"WilsonCoefficients"->coefficients,"Lagrangian"->lag|>]];If[FailureQ[augmented],Throw[augmented,"FM2TheoryStage"]];
 (* This is an internal precision task, not a request for physical output at
    dimension eight. Keep the public dimension-six capability check strict. *)
 newTask=Join[task,<|"EFT"->augmented,"Request"->Join[task["Request"],<|"MaxDimension"->dimension|>],
   "Identity"->theoryIdentity[{task["Identity"],augmented["Identity"],dimension,"auxiliary-precision"}]|>];
 tree=MatchTheoryTree[newTask];If[FailureQ[tree],Throw[tree,"FM2TheoryStage"]];
 <|"Stage"->"tree_auxiliary_basis_complete","Task"->newTask,"Theory"->augmented,"Tree"->tree,"AddedOperators"->added,"UserCoefficients"->eft["WilsonCoefficients"],"Dimension"->dimension,
  "Scope"->"Independent tree-induced auxiliary operators modulo momentum conservation/IBP. This is not a general loop-generated higher-dimensional Green-basis completeness certificate."|>
],"FM2TheoryStage"];
