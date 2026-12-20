(* Local jet calculus. Jet atoms are independent coordinates during differentiation. *)
ClearAll[scalarJetAtom,scalarJetRestore,scalarActionTheory,scalarLoopSeries,scalarLocalRows,scalarWeightAction,scalarFieldDegreeTruncate,scalarConversionLoopLimit,scalarConversionTruncate,substituteConversionAction,canonicalJetSpec,scalarGroupedCanonicalTerms,scalarCanonicalizeByWeight,substituteWeightedShift];
ScalarJet[f_,ind_List]/;!OrderedQ[ind]:=ScalarJet[f,Sort[ind]];
TotalScalarDerivative[expression_,mu_Symbol,fields_List]:=Catch[Module[{jets,atoms,rules,back,atomic,result},
 jets=DeleteDuplicates[Cases[expression,_ScalarJet,{0,Infinity}]];atoms=Table[Unique["jetAtom"],Length[jets]];
 rules=Thread[jets->atoms];back=Thread[atoms->jets];atomic=expression/.rules;
 result=Sum[D[atomic,f]ScalarJet[f,{mu}],{f,fields}]+Sum[D[atomic,atoms[[i]]]ScalarJet[jets[[i,1]],Append[jets[[i,2]],mu]],{i,Length[jets]}];
 Expand[result/.back]
],"FM2TheoryStage"];
SubstituteScalarFields[action_,rules_List,fields_List,dimension_:Infinity]:=Catch[Module[{terms,rows,replacements,base,labels},
 terms=expandTerms[action];
 rows=scalarTermData[#,fields]&/@terms;If[AnyTrue[rows,FailureQ],Throw[SelectFirst[rows,FailureQ],"FM2TheoryStage"]];
 Expand[Total[Table[
  replacements=Table[base=jet[[1]]/.rules;
   (* Each original field occurrence is substituted independently. Contracted
      dummy labels inside its replacement must never be shared with a second
      copy of that replacement, e.g. H_classical^2. *)
   labels=DeleteDuplicates[Flatten[Cases[base,ScalarJet[_,ind_List]:>ind,{0,Infinity}]]];
   base=base/.Thread[labels->Table[Unique["localDummy"],Length[labels]]];
   If[IntegerQ[dimension],base=scalarJetDimensionTruncate[base,fields,dimension-Length[jet[[2]]]]];
   Fold[TotalScalarDerivative[#1,#2,fields]&,base,jet[[2]]],{jet,row["Jets"]}];
  If[IntegerQ[dimension],Fold[scalarJetDimensionTruncate[#1 #2,fields,dimension]&,row["Coefficient"],replacements],
   row["Coefficient"]Times@@replacements],{row,rows}]]]
],"FM2TheoryStage"];
(* Polynomial projection avoids Series differentiating very large local actions.
   The fallback retains the previous series semantics for rational/nonpolynomial
   scaling dependence. The auxiliary variable is evaluated at one only here. *)
scaledPolynomialCut[expression_,scale_Symbol,order_Integer]:=If[PolynomialQ[expression,scale],
 Total[Last/@Select[CoefficientRules[expression,{scale}],First[First[#]]<=order&]],
 Expand[Normal[Series[expression,{scale,0,order}]]/.scale->1]
];
scalarJetDimensionTruncate[action_,fields_List,dimension_Integer]:=Module[{rho=Unique["operatorDimension"]},
 scaledPolynomialCut[action/.Join[{ScalarJet[f_,ind_]:>rho^(Length[ind]+1)ScalarJet[f,ind]},Thread[fields->rho fields]],rho,dimension]
];
scalarFieldDegreeTruncate[action_,fields_List,maxDegree_]:=If[!IntegerQ[maxDegree],action,
 Module[{rho=Unique["fieldDegree"]},
  scaledPolynomialCut[action/.Join[{ScalarJet[f_,ind_]:>rho ScalarJet[f,ind]},Thread[fields->rho fields]],rho,maxDegree]]];
scalarConversionLoopLimit[weight_Integer,targetWeight_Integer,loops_Integer]:=Max[-1,loops-Ceiling[Max[0,weight-targetWeight]/2]];
scalarConversionTruncate[action_,fields_List,maxDegree_,t_,maxWeight_Integer,h_,loops_Integer]:=Module[{cut,rules},
 cut=Expand[scalarFieldDegreeTruncate[action,fields,maxDegree]];
 If[TrueQ[cut===0],Return[0]];
 rules=Select[CoefficientRules[cut,{t}],First[First[#]]<=maxWeight&];
 Expand[Total[Function[row,t^First[First[row]] scalarLoopSeries[Last[row],h,loops]]/@rules]]
];
canonicalJetSpec[jets_List]:=Catch[Module[{indices,counts,labels,canonical,candidates,best,bestMon,bestJets},
 If[jets==={},Throw[<|"Jets"->{},"Monomial"->1,"Fields"->{},"DerivativeOrder"->0,"FieldDegree"->0,"OperatorDimension"->0|>,"FM2TheoryStage"]];
 indices=Flatten[jets[[All,2]]];
 counts=Counts[indices];
 If[!AllTrue[Values[counts],#===2&],Throw[fail["ScalarContractions","Every Lorentz label in a scalar monomial must occur exactly twice."],"FM2TheoryStage"]];
 labels=DeleteDuplicates[indices];
 canonical=Table[Symbol["FeAmMatch2`Lorentz`mu"<>ToString[i]],{i,Length[labels]}];
 candidates=Table[With[{mapped={#[[1]],Sort[#[[2]]]}&/@(jets/.Thread[labels->perm])},
  {Times@@(If[#[[2]]==={},#[[1]],ScalarJet[#[[1]],#[[2]]]]&/@mapped),Sort[mapped]}],{perm,Permutations[canonical]}];
 best=First[SortBy[candidates,First]];
 {bestMon,bestJets}=best;
 <|"Jets"->bestJets,"Monomial"->bestMon,"Fields"->bestJets[[All,1]],"DerivativeOrder"->Length[indices],
   "FieldDegree"->Length[bestJets],"OperatorDimension"->Length[bestJets]+Length[indices]|>
],"FM2TheoryStage"];

scalarGroupedCanonicalTerms[action_,fields_List]:=Catch[Module[{atoms,rules,grouped=<||>,specs=<||>,exps,coeff,jets,spec,mon,fallback,res={}},
 If[TrueQ[action===0],Throw[{},"FM2TheoryStage"]];
 atoms=DeleteDuplicates[Join[fields,Cases[action,_ScalarJet,{0,Infinity}]]];
 If[!PolynomialQ[action,atoms],
  fallback=ExtractScalarTerms[<|"FieldSymbols"->fields,"Lagrangian"->action|>];
  If[FailureQ[fallback],Throw[fallback,"FM2TheoryStage"]];
  Do[spec=canonicalJetSpec[row["Jets"]];If[FailureQ[spec],Throw[spec,"FM2TheoryStage"]];
   mon=spec["Monomial"];specs[mon]=spec;
   grouped[mon]=Lookup[grouped,Key[mon],0]+row["Coefficient"],{row,fallback}],
  rules=CoefficientRules[action,atoms];
  Do[
   {exps,coeff}={First[r],Last[r]};
   If[TrueQ[coeff===0],Continue[]];
   jets=Flatten[MapThread[If[#2===0,{},ConstantArray[If[Head[#1]===ScalarJet,{#1[[1]],Sort[#1[[2]]]},{#1,{}}],#2]]&,{atoms,exps}],1];
   spec=canonicalJetSpec[jets];If[FailureQ[spec],Throw[spec,"FM2TheoryStage"]];
   mon=spec["Monomial"];specs[mon]=spec;
   grouped[mon]=Lookup[grouped,Key[mon],0]+coeff,
   {r,rules}]];
 Do[
  With[{c=Expand[grouped[m]]},
   If[!TrueQ[c===0],AppendTo[res,Join[specs[m],<|"Coefficient"->c|>]]]],
  {m,Keys[grouped]}];
 res
],"FM2TheoryStage"];

scalarCanonicalizeByWeight[action_,fields_List,t_]:=Catch[Module[{expr,rulesT,out=0,k,grouped},
 If[TrueQ[action===0],Throw[0,"FM2TheoryStage"]];
 expr=If[PolynomialQ[action,{t}],action,Expand[action]];
 rulesT=CoefficientRules[expr,{t}];
 Do[
  k=First[First[r]];
  grouped=scalarGroupedCanonicalTerms[Last[r],fields];If[FailureQ[grouped],Throw[grouped,"FM2TheoryStage"]];
  out+=t^k Total[(#["Coefficient"] #["Monomial"])&/@grouped],
  {r,rulesT}];
 out
],"FM2TheoryStage"];

substituteConversionAction[action_,rules_List,fields_List,maxDegree_,t_,maxWeight_Integer,h_,loops_Integer]:=Catch[Module[
 {cut,rulesT,out=0,k,grouped,m,coeff,replacements,base,labels,truncate},
 truncate[x_]:=scalarConversionTruncate[x,fields,maxDegree,t,maxWeight,h,loops];
 cut=truncate[action];
 If[TrueQ[cut===0],Throw[0,"FM2TheoryStage"]];
 rulesT=Select[CoefficientRules[If[PolynomialQ[cut,{t}],cut,Expand[cut]],{t}],First[First[#]]<=maxWeight&];
 Do[
  k=First[First[r]];
  grouped=scalarGroupedCanonicalTerms[Last[r],fields];If[FailureQ[grouped],Throw[grouped,"FM2TheoryStage"]];
  Do[
   m=row["FieldDegree"];coeff=scalarLoopSeries[row["Coefficient"],h,loops];
   If[TrueQ[coeff===0]||(IntegerQ[maxDegree]&&m>maxDegree),Continue[]];
   If[m===0,out+=t^k coeff;Continue[]];
   replacements=Table[
    base=truncate[jet[[1]]/.rules];
    labels=DeleteDuplicates[Flatten[Cases[base,ScalarJet[_,ind_List]:>ind,{0,Infinity}]]];
    base=base/.Thread[labels->Table[Unique["localDummy"],Length[labels]]];
    If[IntegerQ[maxDegree],base=scalarFieldDegreeTruncate[base,fields,maxDegree-m+1]];
    Fold[TotalScalarDerivative[#1,#2,fields]&,base,jet[[2]]],{jet,row["Jets"]}];
   out+=truncate[t^k coeff Fold[truncate[#1 #2]&,1,replacements]],
   {row,grouped}],
  {r,rulesT}];
 scalarCanonicalizeByWeight[out,fields,t]
],"FM2TheoryStage"];

substituteWeightedShift[action_,shiftsByField_Association,fields_List,maxDegree_,t_,w_Integer,maxWeight_Integer,h_,loops_Integer,w0LinearVar_:Automatic]:=Catch[Module[
 {expr,rulesT,outByWeight=<||>,k,exprK,rMax,grouped,m,coeff0,hMin,uList,vList,acc,newAcc,degCap,part,rawShift,base,labels,hCap,out=0},
 If[TrueQ[action===0],Throw[0,"FM2TheoryStage"]];
 expr=If[PolynomialQ[action,{t}],action,Expand[action]];
 rulesT=Select[CoefficientRules[expr,{t}],First[First[#]]<=maxWeight&];
 Do[
  {k,exprK}={First[First[r]],Last[r]};
  If[k+w>maxWeight,
   outByWeight[k]=Lookup[outByWeight,k,0]+exprK;Continue[]];
  If[k===0&&2*w>maxWeight&&w0LinearVar=!=Automatic,
   outByWeight[0]=Lookup[outByWeight,0,0]+exprK;
   outByWeight[w]=Lookup[outByWeight,w,0]+scalarFieldDegreeTruncate[scalarLoopSeries[w0LinearVar,h,loops],fields,maxDegree];
   Continue[]];
  rMax=Quotient[maxWeight-k,w];
  grouped=scalarGroupedCanonicalTerms[exprK,fields];If[FailureQ[grouped],Throw[grouped,"FM2TheoryStage"]];
  Do[
   m=row["FieldDegree"];
   If[IntegerQ[maxDegree]&&m>maxDegree,Continue[]];
   coeff0=scalarLoopSeries[row["Coefficient"],h,loops];
   If[TrueQ[coeff0===0],Continue[]];
   If[m===0,outByWeight[k]=Lookup[outByWeight,k,0]+coeff0;Continue[]];
   hMin=Min[First/@First/@CoefficientRules[coeff0,{h}]];
   hCap=loops-hMin;
   uList=If[#[[2]]==={},#[[1]],ScalarJet[#[[1]],#[[2]]]]&/@row["Jets"];
   vList=Table[
    rawShift=Lookup[shiftsByField,jet[[1]],0];
    If[TrueQ[rawShift===0],0,
     base=If[IntegerQ[maxDegree],scalarFieldDegreeTruncate[rawShift,fields,maxDegree-m+1],rawShift];
     labels=DeleteDuplicates[Flatten[Cases[base,ScalarJet[_,ind_List]:>ind,{0,Infinity}]]];
     base=base/.Thread[labels->Table[Unique["localDummy"],Length[labels]]];
     Fold[TotalScalarDerivative[#1,#2,fields]&,base,jet[[2]]]],
    {jet,row["Jets"]}];
   If[AllTrue[vList,TrueQ[#===0]&],
    outByWeight[k]=Lookup[outByWeight,k,0]+coeff0 row["Monomial"];Continue[]];
   acc=PadRight[{1},rMax+1,0];
   Do[
    degCap=If[IntegerQ[maxDegree],maxDegree-(m-i),Infinity];
    newAcc=Table[
     If[hCap<0,0,
      part=If[TrueQ[acc[[r+1]]===0],0,uList[[i]] acc[[r+1]]]+
           If[r>0&&!TrueQ[acc[[r]]===0]&&!TrueQ[vList[[i]]===0],vList[[i]] acc[[r]],0];
      If[TrueQ[part===0],0,scalarLoopSeries[scalarFieldDegreeTruncate[part,fields,degCap],h,hCap]]],
     {r,0,rMax}];
    acc=newAcc,
    {i,m}];
   Do[
    If[!TrueQ[acc[[r+1]]===0],
     outByWeight[k+r*w]=Lookup[outByWeight,k+r*w,0]+scalarLoopSeries[coeff0 acc[[r+1]],h,loops]],
    {r,0,rMax}],
   {row,grouped}],
  {r,rulesT}];
 Do[
  With[{g=scalarGroupedCanonicalTerms[outByWeight[kw],fields]},
   If[FailureQ[g],Throw[g,"FM2TheoryStage"]];
   out+=t^kw Total[(#["Coefficient"] #["Monomial"])&/@g]],
  {kw,Sort[Keys[outByWeight]]}];
 out
],"FM2TheoryStage"];

scalarActionTheory[theory_,action_]:=Catch[Module[{new=Join[theory,<|"Lagrangian"->Expand[action]|>],terms},
 terms=ExtractScalarTerms[new];If[FailureQ[terms],Throw[terms,"FM2TheoryStage"]];
 new=Join[new,<|"Lagrangian"->scalarCanonicalAction[terms]|>];terms=ExtractScalarTerms[new];Join[new,<|"Terms"->terms|>]
],"FM2TheoryStage"];
scalarCanonicalAction[terms_List]:=Module[{grouped=GroupBy[terms,#["Jets"]&],spec},
 Expand[Total[KeyValueMap[Function[{jets,rows},
  spec=canonicalJetSpec[jets];
  Total[Lookup[rows,"Coefficient"]] spec["Monomial"]],grouped]]]
];
scalarLoopSeries[x_,h_,n_]:=If[TrueQ[x===0],0,
 If[PolynomialQ[x,h],
  Expand[Total[Function[row,h^First[First[row]] Last[row]]/@Select[CoefficientRules[x,{h}],First[First[#]]<=n&]]],
  Expand[Normal[Series[x,{h,0,n}]]]]];
scalarWeightAction[theory_,t_]:=Total[(#["Coefficient"] t^Max[0,#["OperatorDimension"]-4] Times@@(ScalarJet[#[[1]],#[[2]]]&/@#["Jets"]))&/@theory["Terms"]]/.ScalarJet[f_,{}]:>f;
scalarLocalRows[theory_,action_]:=Catch[Module[{grouped,byChannel,rows={},momenta,geom,spVars,rules,accum,mon},
 grouped=scalarGroupedCanonicalTerms[action,theory["FieldSymbols"]];If[FailureQ[grouped],Throw[grouped,"FM2TheoryStage"]];
 byChannel=GroupBy[Select[grouped,#["FieldDegree"]>0&],Sort[#["Fields"]]&];
 Do[
  momenta=independentExternalMomenta[Length[channel]];
  accum=<||>;
  Do[
   geom=canonicalLocalMomentum[row,channel,momenta];If[FailureQ[geom],Throw[geom,"FM2TheoryStage"]];
   If[TrueQ[geom===0],Continue[]];
   spVars=DeleteDuplicates[Cases[geom,_SP,{0,Infinity}]];
   rules=If[spVars==={},{{}->geom},CoefficientRules[geom,spVars]];
   Do[
    mon=If[spVars==={},1,Times@@MapThread[Power,{spVars,First[rule]}]];
    accum[mon]=Lookup[accum,Key[mon],0]+row["Coefficient"]*Last[rule],
    {rule,rules}],
   {row,byChannel[channel]}];
  rows=Join[rows,DeleteCases[Expand/@Values[accum],0]],
  {channel,Keys[byChannel]}];
 rows
],"FM2TheoryStage"];

(* Classical heavy EOM, simultaneous iteration in field/derivative weight.
   Only the UV canonical free kernel is assumed; no phi4/phi6 channel is built in. *)
classicalHeavyAction[uv_Association,maxdim_Integer]:=Catch[Module[{fields,heavy,light,masses,interaction,potential,solutions,rho,truncate,next,mu,action},
 fields=uv["FieldSymbols"];
 heavy=Lookup[Select[uv["Fields"],#["Role"]==="heavy"&],"Symbol"];light=Complement[fields,heavy];
 masses=Association[Table[f["Symbol"]->f["Mass"],{f,uv["Fields"]}]];
 interaction=scalarActionTheory[uv,uv["Lagrangian"]-freeScalarAction[uv]];If[FailureQ[interaction],Throw[interaction,"FM2TheoryStage"]];
 If[AnyTrue[interaction["Terms"],#["DerivativeOrder"]>0&],Throw[fail["TreeUVCapability","This classical EOM backend requires canonical scalar kinetic terms and a polynomial nonderivative UV interaction."],"FM2TheoryStage"]];
 potential=-interaction["Lagrangian"];
 If[AnyTrue[heavy,TrueQ[masses[#]===0]&]||AnyTrue[interaction["Terms"],#["FieldDegree"]<3&&#["Coefficient"]=!=0&],Throw[fail["TreeVacuumCapability","Expand about a stationary tree vacuum with diagonal declared masses before using this backend."],"FM2TheoryStage"]];
 rho=Unique["localWeight"];mu=Unique["eomLorentz"];
 truncate[x_]:=scalarJetDimensionTruncate[x,light,maxdim];
 solutions=Thread[heavy->0];
 Do[mu=Unique["eomLorentz"];next=Table[With[{f=f},f->scalarActionTheory[<|"FieldSymbols"->light|>,truncate[-(SubstituteScalarFields[D[potential,f],solutions,fields,maxdim]+TotalScalarDerivative[TotalScalarDerivative[f/.solutions,mu,light],mu,light])/masses[f]^2]]["Lagrangian"]],{f,heavy}];
  If[next===solutions,Break[]];solutions=next,{maxdim+1}];
 action=truncate[SubstituteScalarFields[uv["Lagrangian"],solutions,fields,maxdim]];
 action=scalarActionTheory[<|"FieldSymbols"->light|>,action];If[FailureQ[action],Throw[action,"FM2TheoryStage"]];
 <|"HeavySolution"->solutions,"Lagrangian"->action["Lagrangian"],"Dimension"->maxdim|>
],"FM2TheoryStage"];
MatchTheoryTree[task_Association]:=Catch[Module[{eft=task["EFT"],eliminated,action,response,rhs,solve,eftAction,residual},
 eliminated=classicalHeavyAction[task["UV"],task["Request"]["MaxDimension"]];If[FailureQ[eliminated],Throw[eliminated,"FM2TheoryStage"]];
 action=eliminated["Lagrangian"]/.(Reverse/@task["LightFieldMap"]);
 response=BuildOperatorResponses[eft];If[FailureQ[response],Throw[response,"FM2TheoryStage"]];
 rhs=Table[With[{row=row},With[{v=canonicalMomentumPolynomial[ScalarLocalVertex[scalarActionTheory[eft,action],row["ExternalFields"],row["Momenta"]],row["Momenta"]]},
  If[row["Variables"]==={},v,Fold[Coefficient[#1,First[#2],Last[#2]]&,v,Transpose[{row["Variables"],row["Powers"]}]]]]],{row,response["Rows"]}];
 solve=SolveExactSystem[response["Matrix"],Expand[rhs-response["Known"]],response["Coefficients"]];If[FailureQ[solve],Throw[solve,"FM2TheoryStage"]];
 eftAction=eft["Lagrangian"]/.solve["Rules"];residual=scalarLocalRows[eft,Expand[action-eftAction]];If[FailureQ[residual],Throw[residual,"FM2TheoryStage"]];
 If[residual=!={},Throw[Failure["GreenCoverage",<|"MessageTemplate"->"The user Green action does not cover the tree hard action.","Residuals"->residual|>],"FM2TheoryStage"]];
 <|"Stage"->"tree_green_complete","Rules"->solve["Rules"],"Lagrangian"->eftAction,"HeavySolution"->eliminated["HeavySolution"],"RawEffectiveAction"->action,"Residuals"->residual,"ResponseSolve"->solve|>
],"FM2TheoryStage"];
