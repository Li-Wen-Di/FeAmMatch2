(* Full-action scalar field transformations. All response equations are derived
   from user actions; there are no process-specific coefficient identities. *)
ClearAll[scalarKineticMatrix,scalarTransformationCandidates,factorLinearConversionSystem,solveScalarTransformation];
scalarKineticMatrix[theory_,action_]:=Catch[Module[{fields=theory["FieldSymbols"],p=Unique["kineticMomentum"],q=Unique["kineticMomentum"],local},
 local=scalarActionTheory[theory,action];If[FailureQ[local],Throw[local,"FM2TheoryStage"]];
 Table[Coefficient[expandScalarProducts[ScalarLocalVertex[local,{a,b},{p,q}]/.q->-p,{p}],SP[p,p]],{a,fields},{b,fields}]
],"FM2TheoryStage"];
CanonicalizeFields[theory_Association,action_,h_Symbol,loops_Integer:2]:=Catch[Module[{k,k0,s0,a,b,s,fields=theory["FieldSymbols"],rules,transformed,residual},
 k=scalarKineticMatrix[theory,action];If[FailureQ[k],Throw[k,"FM2TheoryStage"]];
 k=Map[scalarLoopSeries[#,h,loops]&,k,{2}];k0=k/.h->0;
 If[!DiagonalMatrixQ[k0]||AnyTrue[Diagonal[k0],#===0&],Throw[fail["TreeKineticMatrix","This symbolic normalization backend requires a nonzero diagonal tree kinetic matrix. Rotate the tree fields in the input first."],"FM2TheoryStage"]];
 s0=DiagonalMatrix[1/Sqrt[#]&/@Diagonal[k0]];
 a=Map[Coefficient[#,h,1]&,Simplify[Transpose[s0].k.s0],{2}];
 b=Map[Coefficient[#,h,2]&,Simplify[Transpose[s0].k.s0],{2}];
 s=s0.(IdentityMatrix[Length[fields]]-h a/2+h^2(3a.a/8-b/2));s=Map[scalarLoopSeries[#,h,loops]&,s,{2}];
 rules=Thread[fields->s.fields];transformed=scalarLoopSeries[SubstituteScalarFields[action,rules,fields],h,loops];
 residual=Map[Simplify[scalarLoopSeries[#,h,loops]]&,Transpose[s].k.s-IdentityMatrix[Length[fields]],{2}];
 If[AnyTrue[Flatten[residual],#=!=0&],Throw[Failure["KineticResidual",<|"MessageTemplate"->"Kinetic matrix normalization failed.","Residuals"->residual|>],"FM2TheoryStage"]];
 <|"Lagrangian"->transformed,"FieldRules"->rules,"Matrix"->s,"OriginalKineticMatrix"->k,"Residuals"->residual|>
],"FM2TheoryStage"];

scalarShiftParityAllowed[targetField_,monomialFields_List,parities_List]:=AllTrue[parities,Function[odd,
 EvenQ[If[MemberQ[odd,targetField],1,0]+Count[monomialFields,x_/;MemberQ[odd,x]]]]];
scalarTransformationCandidates[fields_List,weight_Integer,maxFieldDegree_:Infinity,parities_List:{}]:=Catch[Module[
 {rows={},maxDeg=If[IntegerQ[maxFieldDegree],Min[1+weight,maxFieldDegree],1+weight],variable,combos,monomials,kMax},
 (* Symmetric linear map fixes arbitrary orthogonal field rotations. *)
 Do[
  If[scalarShiftParityAllowed[fields[[i]],{fields[[j]]},parities],
   variable=Unique["symmetricFieldMap"];
   AppendTo[rows,<|"Field"->fields[[i]],"Expression"->fields[[j]],"Variable"->variable|>];
   If[i=!=j,AppendTo[rows,<|"Field"->fields[[j]],"Expression"->fields[[i]],"Variable"->variable|>]]],
  {i,Length[fields]},{j,i,Length[fields]}];
 (* Linear derivative shifts: Box^(k/2) field_j for even k = 2..weight. *)
 Do[
  If[scalarShiftParityAllowed[fields[[i]],{fields[[j]]},parities],
   Do[AppendTo[rows,<|"Field"->fields[[i]],"Expression"->monomial,"Variable"->Unique["derivativeFieldMap"]|>],
    {monomial,scalarDerivativeMonomials[{fields[[j]]},k]}]],
  {k,2,weight,2},{i,Length[fields]},{j,Length[fields]}];
 (* Nonlinear shifts of field degree 2..maxDeg and even derivative order 0..(1+weight-deg). *)
 Do[
  combos=Table[fields[[#]]&/@tuple,{tuple,nondecreasingTuples[Length[fields],deg]}];
  kMax=1+weight-deg;
  Do[
   If[scalarShiftParityAllowed[fields[[i]],beta,parities],
    Do[
     monomials=scalarDerivativeMonomials[beta,k];
     Do[AppendTo[rows,<|"Field"->fields[[i]],"Expression"->monomial,"Variable"->Unique["nonlinearFieldMap"]|>],{monomial,monomials}],
     {k,0,kMax,2}]],
   {i,Length[fields]},{beta,combos}],
  {deg,2,maxDeg}];
 rows
],"FM2TheoryStage"];
DeriveBasisConversion[green_Association,physical_Association,request_Association:<||>]:=Catch[Module[
 {dimension=Lookup[request,"MaxDimension",6],conversionDim,maxFieldDegree,fields=green["FieldSymbols"],mapping,candidates,parities,greenParities,physParities},
 If[!IntegerQ[dimension]||dimension<4,Throw[fail["ConversionDimension","Target basis conversion dimension must be an integer at least four."],"FM2TheoryStage"]];
 conversionDim=Lookup[request,"ConversionMaxDimension",dimension];
 If[!IntegerQ[conversionDim]||conversionDim<dimension,Throw[fail["ConversionDimension","ConversionMaxDimension cannot be smaller than MaxDimension."],"FM2TheoryStage"]];
 maxFieldDegree=Lookup[request,"MaxFieldDegree",If[conversionDim>dimension,dimension,Infinity]];
 mapping=Lookup[request,"PhysicalFieldMap",Thread[physical["FieldSymbols"]->fields]];
 If[Length[physical["FieldSymbols"]]=!=Length[fields]||Sort[Last/@mapping]=!=Sort[fields],Throw[fail["PhysicalFieldMap","Supply a bijective target-to-Green field map."],"FM2TheoryStage"]];
 If[!TrueQ[CheckLinearDependence[physical]["Independent"]],Throw[fail["PhysicalBasisDependent","The target local physical action contains dependent coefficient directions."],"FM2TheoryStage"]];
 greenParities=scalarExactParities[green];
 physParities=scalarExactParities[Join[physical,<|"FieldSymbols"->fields,"Lagrangian"->(physical["Lagrangian"]/.mapping)|>]];
 parities=Intersection[greenParities,physParities];
 candidates=Association[Table[w->scalarTransformationCandidates[fields,w,If[IntegerQ[maxFieldDegree],maxFieldDegree-1,Infinity],parities],{w,1,conversionDim-4}]];
 <|"Schema"->"feammatch2.basis-conversion.v1","Green"->green,"Physical"->physical,"PhysicalFieldMap"->mapping,"Candidates"->candidates,
  "MaxFieldDegree"->maxFieldDegree,"ConversionMaxDimension"->conversionDim,"ExactParities"->parities,
  "Request"->Join[<|"MaxDimension"->dimension,"ConversionMaxDimension"->conversionDim,"Loops"->2,"LoopSymbol"->modelSymbol["h"]|>,request],
  "Identity"->theoryIdentity[{green["Identity"],physical["Identity"],request,conversionDim,maxFieldDegree}],
  "Convention"->"Symmetric linear field maps; free transformation directions are set to zero only if every target coefficient is unique."|>
],"FM2TheoryStage"];

factorLinearConversionSystem[mat_List,nPhys_Integer,nVars_Integer]:=Catch[Module[
 {rref,pivCols,freeCols,matPiv,rrefT,pivRows,invSq,hasSymDenom},
 rref=RowReduce[mat];
 pivCols=First/@DeleteCases[FirstPosition[#,x_/;!TrueQ[x===0],None,{1},Heads->False]&/@rref,None];
 freeCols=Complement[Range[nVars],pivCols];
 If[nPhys>0&&(!SubsetQ[pivCols,Range[nPhys]]||(freeCols=!={}&&!AllTrue[Flatten[rref[[1;;nPhys,freeCols]]],TrueQ[Together[#]===0]&])),
  Throw[Failure["BasisConvention",<|"MessageTemplate"->"The field convention leaves physical coefficients undetermined.","UnfixedColumns"->freeCols|>],"FM2TheoryStage"]];
 If[pivCols==={},
  Throw[<|"PivCols"->{},"FreeCols"->freeCols,"PivRows"->{},"InvSq"->{},"HasSymDenom"->False|>,"FM2TheoryStage"]];
 matPiv=mat[[All,pivCols]];
 rrefT=RowReduce[Transpose[matPiv]];
 pivRows=First/@DeleteCases[FirstPosition[#,x_/;!TrueQ[x===0],None,{1},Heads->False]&/@rrefT,None];
 invSq=Inverse[matPiv[[pivRows]]];
 hasSymDenom=!FreeQ[invSq,Power[_,_?Negative]];
 <|"PivCols"->pivCols,"FreeCols"->freeCols,"PivRows"->pivRows,"InvSq"->invSq,"HasSymDenom"->hasSymDenom|>
],"FM2TheoryStage"];

solveScalarTransformation[equations_List,physical_List,fieldVariables_List,cachedFactor_:Automatic]:=Catch[Module[
 {variables=Join[physical,fieldVariables],nPhys=Length[physical],nVars,arrays,b,mat,fact,pivCols,freeCols,pivRows,invSq,hasSymDenom,xPiv,xFull,residuals},
 nVars=Length[variables];
 If[equations==={},
  If[nPhys>0,Throw[Failure["BasisConvention",<|"MessageTemplate"->"The field convention leaves physical coefficients undetermined.","Unfixed"->physical,"PhysicalValues"->physical|>],"FM2TheoryStage"]];
  Throw[<|"Rules"->Thread[fieldVariables->0],"UnfixedFieldGauge"->fieldVariables,"Residuals"->{},"Matrix"->{},"Factor"->None|>,"FM2TheoryStage"]];
 If[nVars===0,
  residuals=DeleteCases[Together/@Expand[equations],0];
  If[residuals=!={},Throw[Failure["BasisCoverage",<|"MessageTemplate"->"The target action and allowed local field redefinitions do not span the Green action.","Equations"->equations|>],"FM2TheoryStage"]];
  Throw[<|"Rules"->{},"UnfixedFieldGauge"->{},"Residuals"->ConstantArray[0,Length[equations]],"Matrix"->{},"Factor"->None|>,"FM2TheoryStage"]];
 arrays=CoefficientArrays[equations,variables];
 If[Length[arrays]>2,Throw[fail["NonlinearConversionEquation","Expected linear local-action conversion equations."],"FM2TheoryStage"]];
 b=Normal[arrays[[1]]];
 mat=If[Length[arrays]===2,Normal[arrays[[2]]],ConstantArray[0,{Length[equations],nVars}]];
 fact=If[AssociationQ[cachedFactor]&&Lookup[cachedFactor,"Matrix",None]===mat,cachedFactor["Factor"],
  factorLinearConversionSystem[mat,nPhys,nVars]];
 If[FailureQ[fact],
  If[First[fact]==="BasisConvention",
   Throw[Failure["BasisConvention",<|"MessageTemplate"->"The field convention leaves physical coefficients undetermined.","Unfixed"->variables[[Lookup[fact[[2]],"UnfixedColumns",{}]]],"PhysicalValues"->physical|>],"FM2TheoryStage"]];
  Throw[fact,"FM2TheoryStage"]];
 {pivCols,freeCols,pivRows,invSq,hasSymDenom}=Lookup[fact,{"PivCols","FreeCols","PivRows","InvSq","HasSymDenom"}];
 xFull=ConstantArray[0,nVars];
 If[pivCols=!={},
  xPiv=If[hasSymDenom,Together/@(invSq.(-b[[pivRows]])),Expand/@(invSq.(-b[[pivRows]]))];
  xFull[[pivCols]]=xPiv];
 residuals=DeleteCases[Expand[mat.xFull+b],0];
 If[residuals=!={},residuals=DeleteCases[Together/@residuals,0]];
 If[residuals=!={},Throw[Failure["BasisCoverage",<|"MessageTemplate"->"The target action and allowed local field redefinitions do not span the Green action.","Equations"->equations,"Residuals"->residuals|>],"FM2TheoryStage"]];
 <|"Rules"->Thread[variables->xFull],"UnfixedFieldGauge"->variables[[freeCols]],"Residuals"->ConstantArray[0,Length[equations]],"Matrix"->mat,"Factor"->fact|>
],"FM2TheoryStage"];

applyBasisConversionExact[conversion_Association,rules_List]:=Catch[Module[
 {green=conversion["Green"],physical=conversion["Physical"],request=conversion["Request"],fields,t,h,loops,maxWeight,maxDeg,
  weighted,weightedTerms,leading,normal,action,target,coeffs,known,physicalValues,newVariables,active,correction,candidates,fieldVars,delta,
  rawShifts,solvedShifts,action0,linearVar,knownW,knownByLoop,varPart,fieldAccum,physAccum,fieldVarsN,newVarsN,trialField,trialPhys,exprN,equations,sol,deltaSolved,
  matrixCache,fieldMaps={},reports={},desired,residual},
 fields=green["FieldSymbols"];t=Unique["eftWeight"];h=request["LoopSymbol"];loops=request["Loops"];
 maxWeight=Lookup[conversion,"ConversionMaxDimension",request["MaxDimension"]]-4;
 maxDeg=Lookup[conversion,"MaxFieldDegree",Infinity];
 coeffs=physical["WilsonCoefficients"];target=physical["Lagrangian"]/.conversion["PhysicalFieldMap"];
 weighted=scalarWeightAction[green,t]/.rules;
 (* Field-degree pruning requires vanishing light-field tadpoles because a
    constant field shift would lower field multiplicity. *)
 If[IntegerQ[maxDeg],
  weightedTerms=ExtractScalarTerms[Join[green,<|"Lagrangian"->weighted|>]];
  If[FailureQ[weightedTerms],Throw[weightedTerms,"FM2TheoryStage"]];
  If[AnyTrue[weightedTerms,#["FieldDegree"]===1&&#["Coefficient"]=!=0&],
   Throw[fail["LightTadpoleConversion","Higher-dimensional basis conversion with n<=MaxDimension pruning requires vanishing light-field tadpoles."],"FM2TheoryStage"]]];
 leading=Coefficient[Expand[weighted],t,0];
 normal=CanonicalizeFields[green,leading,h,loops];If[FailureQ[normal],Throw[normal,"FM2TheoryStage"]];
 action=substituteConversionAction[weighted,normal["FieldRules"],fields,maxDeg,t,maxWeight,h,loops];
 If[FailureQ[action],Throw[action,"FM2TheoryStage"]];
 physicalValues=ConstantArray[0,Length[coeffs]];
 known=target/.Thread[coeffs->0];
 Do[
  active=Select[Range[Length[coeffs]],Max[0,-physical["Parameters"][coeffs[[#]]]["Dimension"]]<=w&];
  newVariables=Table[Unique["physicalWeightCoefficient"],Length[active]];
  correction=Total[MapThread[#1 D[target,coeffs[[#2]]]&,{newVariables,active}]];
  candidates=If[w===0,{},conversion["Candidates"][w]];fieldVars=DeleteDuplicates[Lookup[candidates,"Variable",{}]];
  rawShifts=Association[Table[f->Total[(#["Variable"]#["Expression"]&/@Select[candidates,#["Field"]===f&])],{f,fields}]];
  delta=Table[f->(f+t^w rawShifts[f]),{f,fields}];
  (* At fixed weight w, delta^(w) enters linearly through the w=0 action only.
     Solving order by order in h keeps every linear system purely tree-level in its matrix.
     Retain full loop order 0..loops at every weight because loop-induced hard mass
     thresholds m_G^2 ~ h M^2 promote higher-weight terms into lower inverse-mass orders. *)
  action0=Coefficient[action,t,0];
  linearVar=If[w===0,0,Coefficient[substituteWeightedShift[action0,rawShifts,fields,maxDeg,t,w,w,h,loops],t,w]];
  If[FailureQ[linearVar],Throw[linearVar,"FM2TheoryStage"]];
  desired=known+Total[MapThread[#1 D[target,#2]&,{physicalValues,coeffs}]];
  knownW=Coefficient[action,t,w]-Coefficient[desired,t,w];
  knownByLoop=Association[First[First[#]]->Last[#]&/@CoefficientRules[If[PolynomialQ[knownW,{h}],knownW,Expand[knownW]],{h}]];
  varPart=linearVar-correction;
  fieldAccum=Thread[fieldVars->0];physAccum=Thread[newVariables->0];
  matrixCache=None;
  Do[
   fieldVarsN=Table[Unique["fieldMapLoop"],Length[fieldVars]];
   newVarsN=Table[Unique["physCoeffLoop"],Length[active]];
   trialField=Thread[fieldVars->((fieldVars/.fieldAccum)+h^n fieldVarsN)];
   trialPhys=Thread[newVariables->((newVariables/.physAccum)+h^n newVarsN)];
   exprN=Lookup[knownByLoop,n,0]+Coefficient[Expand[varPart/.Join[trialField,trialPhys]],h,n];
   equations=scalarLocalRows[green,exprN];If[FailureQ[equations],Throw[equations,"FM2TheoryStage"]];
   sol=solveScalarTransformation[equations,newVarsN,fieldVarsN,matrixCache];If[FailureQ[sol],Throw[sol,"FM2TheoryStage"]];
   If[matrixCache===None&&AssociationQ[sol["Factor"]],matrixCache=<|"Matrix"->sol["Matrix"],"Factor"->sol["Factor"]|>];
   fieldAccum=Thread[fieldVars->Expand[(fieldVars/.fieldAccum)+h^n(fieldVarsN/.sol["Rules"])]];
   physAccum=Thread[newVariables->Expand[(newVariables/.physAccum)+h^n(newVarsN/.sol["Rules"])]];
   AppendTo[reports,<|"Weight"->w,"Loop"->n,"Solve"->KeyDrop[sol,{"Matrix","Factor"}]|>],
   {n,0,loops}];
  Do[physicalValues[[active[[j]]]]+=t^w(newVariables[[j]]/.physAccum),{j,Length[active]}];
  If[w>0,
   solvedShifts=Association[Table[f->Expand[rawShifts[f]/.fieldAccum],{f,fields}]];
   deltaSolved=Table[f->(f+t^w solvedShifts[f]),{f,fields}];
   action=substituteWeightedShift[action,solvedShifts,fields,maxDeg,t,w,maxWeight,h,loops,linearVar/.fieldAccum];
   If[FailureQ[action],Throw[action,"FM2TheoryStage"]];
   AppendTo[fieldMaps,deltaSolved]],
  {w,0,maxWeight}];
 desired=known+Total[MapThread[#1 D[target,#2]&,{physicalValues,coeffs}]];
 residual=scalarLocalRows[green,scalarConversionTruncate[action-desired,fields,maxDeg,t,maxWeight,h,loops]];
 If[FailureQ[residual],Throw[residual,"FM2TheoryStage"]];
 If[residual=!={},Throw[Failure["PhysicalActionResidual",<|"MessageTemplate"->"The transformed full action differs from the physical target.","Residuals"->residual|>],"FM2TheoryStage"]];
 physicalValues=scalarLoopSeries[#,h,loops]&/@(physicalValues/.t->1);
 <|"Stage"->"physical_complete","Rules"->Thread[coeffs->physicalValues],"Lagrangian"->(physical["Lagrangian"]/.Thread[coeffs->physicalValues]),
  "KineticNormalization"->normal,"WeightedFieldMaps"->fieldMaps,"WeightSymbol"->t,"Solves"->reports,"Residuals"->residual,"BasisIdentity"->physical["Identity"]|>
],"FM2TheoryStage"];

(* Prove the map with independent short coefficient symbols before substituting
   long loop expressions. This preserves exact low-loop products while keeping
   the local-action linear solve independent of expression size. *)
ApplyBasisConversion[conversion_Association,rules_List,targetCoefficients_:All]:=Catch[Module[
 {green=conversion["Green"],physical=conversion["Physical"],h=conversion["Request"]["LoopSymbol"],loops=conversion["Request"]["Loops"],
  targetWeight=conversion["Request"]["MaxDimension"]-4,coefficients,values,kinetic,kineticCoefficients,formal={},back={},value,part,symbol,compiled,resultRules,normal,fieldMaps,identity,opWeight,lmax,targetSet},
 coefficients=green["WilsonCoefficients"];
 If[Sort[First/@rules]=!=Sort[coefficients]||Length[rules]=!=Length[coefficients],Throw[fail["ConversionInputs","Supply exactly one matching value for every input Green coefficient."],"FM2TheoryStage"]];
 values=coefficients/.rules;
 If[!FreeQ[values,_SP|_ScalarJet]||AnyTrue[green["FieldSymbols"],!FreeQ[values,#]&],Throw[fail["NonlocalCoefficient","Matching coefficient values must not contain external kinematics or scalar fields."],"FM2TheoryStage"]];
 kinetic=scalarKineticMatrix[green,green["Lagrangian"]];If[FailureQ[kinetic],Throw[kinetic,"FM2TheoryStage"]];
 kineticCoefficients=Select[coefficients,!FreeQ[kinetic,#]&];identity=StringTake[conversion["Identity"],12];
 Do[value=0;
  opWeight=Max[0,-green["Parameters"][coefficients[[i]]]["Dimension"]];
  lmax=scalarConversionLoopLimit[opWeight,targetWeight,loops];
  Do[part=Coefficient[scalarLoopSeries[values[[i]],h,lmax],h,n];
   If[TrueQ[part===0]||(n===0&&MemberQ[kineticCoefficients,coefficients[[i]]]),value+=h^n part,
    symbol=Symbol["FeAmMatch2`Conversion"<>identity<>"`g"<>ToString[i]<>"L"<>ToString[n]];AppendTo[back,symbol->part];value+=h^n symbol],{n,0,lmax}];
  AppendTo[formal,coefficients[[i]]->value],{i,Length[coefficients]}];
 compiled=applyBasisConversionExact[conversion,formal];If[FailureQ[compiled],Throw[compiled,"FM2TheoryStage"]];
 targetSet=If[targetCoefficients===All,physical["WilsonCoefficients"],targetCoefficients];
 resultRules=Function[rule,If[MemberQ[targetSet,First[rule]],First[rule]->scalarLoopSeries[Last[rule]/.back,h,loops],rule]]/@compiled["Rules"];
 normal=compiled["KineticNormalization"]/.back;
 fieldMaps=If[targetCoefficients===All,compiled["WeightedFieldMaps"]/.back,compiled["WeightedFieldMaps"]];
 Join[compiled,<|"Rules"->resultRules,"Lagrangian"->(physical["Lagrangian"]/.resultRules),"KineticNormalization"->normal,"WeightedFieldMaps"->fieldMaps,
  "FormalCoefficientMap"->compiled["Rules"],"CoefficientSubstitutions"->back,"FormalGreenInputs"->formal,
  "MapDerivation"->"Full-action field transformations solved with independent loop coefficients, followed by exact substitution and loop truncation. Tree kinetic constraints are kept exact."|>]
],"FM2TheoryStage"];

(* Use the same UV-parameter projection for direct output and map replay.
   At loop order j, up to loops-j light mass squares can be replaced by
   threshold shifts of order h M^2. Other soft parameters have no such shift. *)
physicalWeightCut[expr_,spec_,light_List,dim_Integer]:=Module[
 {rho=Unique["matchingWeight"],weights,other,budget=spec["MaxDimension"]-dim,
  h=Lookup[spec,"LoopSymbol",modelSymbol["h"]],loops=spec["Loops"],value=expr},
 weights=Join[Association[(#->1)& /@ light],spec["ParameterWeights"]];
 If[Lookup[spec,"BasisConversionCounting","FixedUVLightMass"]==="EFTSoftMass",
  other=KeyDrop[weights,light];
  If[AnyTrue[Values[other],#>0&],
   value=scaledPolynomialCut[value/.KeyValueMap[#1->rho^#2 #1&,other],rho,budget]];
  AssociateTo[weights,h->2];budget+=2 loops];
 scaledPolynomialCut[value/.KeyValueMap[#1->rho^#2 #1&,weights],rho,budget]
];

(* Export the symbolic map and the additional Green precision used by it. *)
physicalCoefficientMap[physical_,basis_,greenRules_,workingRules_,task_,higherGreen_:None,higherPhysical_:None]:=Module[
 {h=modelSymbol["h"],loops,formal,placeholders,backMap,userCoeffs,userInputs={},higherInputs={},light,targetRules,usedPlaceholders,higherGreenMeta,higherPhysMeta},
 h=Lookup[task["Request"],"LoopSymbol",h];loops=task["Request"]["Loops"];
 userCoeffs=task["EFT"]["WilsonCoefficients"];
 targetRules=Select[physical["FormalCoefficientMap"],MemberQ[basis["WilsonCoefficients"],First[#]]&];
 formal=physical["FormalGreenInputs"];placeholders=First/@physical["CoefficientSubstitutions"];
 backMap=Association[physical["CoefficientSubstitutions"]];
 usedPlaceholders=DeleteDuplicates[Cases[Last/@targetRules,s_Symbol/;MemberQ[placeholders,s],Infinity]];
 Do[
  Do[
   With[{part=Coefficient[Last[rule],h,n]},
    If[MemberQ[usedPlaceholders,part],
     If[MemberQ[userCoeffs,First[rule]],
      AppendTo[userInputs,part->{First[rule],n}],
      AppendTo[higherInputs,part->backMap[part]]]]],
   {n,0,loops}],
  {rule,formal}];
 light=Lookup[Select[task["UV"]["Fields"],#["Role"]==="light"&],"Mass",{}];
 higherGreenMeta=If[AssociationQ[higherGreen],
  Map[KeyTake[#,{"Coefficient","Operator","Channel","DerivativeOrder","Dimension"}]&,Lookup[higherGreen,"AddedOperators",{}]],{}];
 higherPhysMeta=If[AssociationQ[higherPhysical],
  Map[KeyTake[#,{"Coefficient","Operator","RawABCOperator","Dimension","Type"}]&,Lookup[higherPhysical,"AddedOperators",{}]],{}];
 With[{counting=Lookup[task["Request"],"BasisConversionCounting","FixedUVLightMass"]},
 <|"Schema"->If[counting==="EFTSoftMass","feammatch2.physical-coefficient-map.v2","feammatch2.physical-coefficient-map.v1"],
   "BasisConversionCounting"->counting,
   "Rules"->targetRules,"LoopCoefficientInputs"->userInputs,
   "GreenPrecisionCorrections"->MapThread[First[#1]->Expand[Last[#2]-Last[#1]]&,{greenRules,workingRules}],
   "HigherDimGreenInputs"->higherInputs,
   "HigherDimGreenBasis"->higherGreenMeta,
   "HigherDimPhysicalBasis"->higherPhysMeta,
   "ConversionMaxDimension"->Lookup[physical,"ConversionMaxDimension",task["Request"]["MaxDimension"]],
   "LoopSymbol"->h,"Loops"->loops,"MaxDimension"->task["Request"]["MaxDimension"],
   "LightMasses"->light,"ParameterWeights"->task["Request"]["ParameterWeights"],
   "PhysicalDimensions"->Association[Table[c->(4-basis["Parameters"][c]["Dimension"]),{c,basis["WilsonCoefficients"]}]]|>]
];

ReconstructPhysicalCoefficients[map_Association,green_List]:=Module[
 {working,inputs,higherInputs,allInputs,h,loops,dims,source,needed},
 If[!MemberQ[{{"feammatch2.physical-coefficient-map.v1","FixedUVLightMass"},
              {"feammatch2.physical-coefficient-map.v2","EFTSoftMass"}},
             {Lookup[map,"Schema",None],Lookup[map,"BasisConversionCounting","FixedUVLightMass"]}]||!MatchQ[green,{___Rule}],
  Return[fail["CoefficientMap","Supply a physical coefficient map and its Green coefficient rules."]]];
 source=Association[green];needed=First/@map["GreenPrecisionCorrections"];
 If[Sort[Keys[source]]=!=Sort[needed]||Length[green]=!=Length[needed],
  Return[fail["CoefficientMap","Green coefficient symbols do not match the physical coefficient map."]]];
 working=Association[(First[#]->(source[First[#]]+Last[#]))& /@ map["GreenPrecisionCorrections"]];
 h=map["LoopSymbol"];loops=map["Loops"];
 inputs=Map[Function[rule,With[{sourceSpec=Last[rule]},
   First[rule]->Coefficient[Expand[working[sourceSpec[[1]]]],h,sourceSpec[[2]]]]],map["LoopCoefficientInputs"]];
 higherInputs=Lookup[map,"HigherDimGreenInputs",{}];
 allInputs=Join[inputs,higherInputs];
 dims=map["PhysicalDimensions"];
 Map[Function[rule,First[rule]->Factor[physicalWeightCut[scalarLoopSeries[Last[rule]/.allInputs,h,loops],
   map,map["LightMasses"],dims[First[rule]]]]],map["Rules"]]
];
