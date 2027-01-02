(* A local action insertion is represented explicitly in the UFO. The marker
   counts insertions independently of QGRAF's per-vertex enumeration order. *)
PrepareInsertionTheory[theory_Association,correction_]:=Catch[Module[
 {local,terms,parameters=theory["Parameters"],lag=0,quadratic=0,spurion,marker,coefficient,identity,index=0,rules={},rows={},operator,prepared,fields=theory["Fields"]},
 local=scalarActionTheory[theory,correction];If[FailureQ[local],Throw[local,"FM2TheoryStage"]];
 terms=Select[local["Terms"],#["FieldDegree"]>0&&#["Coefficient"]=!=0&];identity=StringTake[theoryIdentity[{theory["Identity"],correction}],12];
 marker=Symbol["FeAmMatch2`Insert"<>identity<>"`marker"];AssociateTo[parameters,marker-><|"Dimension"->0,"Value"->1/97|>];
 Do[index++;coefficient=Symbol["FeAmMatch2`Insert"<>identity<>"`delta"<>ToString[index]];
  operator=Times@@(If[#[[2]]==={},#[[1]],ScalarJet[#[[1]],#[[2]]]]&/@row["Jets"]);
  AssociateTo[parameters,coefficient-><|"Dimension"->4-row["OperatorDimension"],"Value"->1/101|>];
  AppendTo[rules,coefficient->row["Coefficient"]];If[row["FieldDegree"]===2,quadratic+=coefficient operator,lag+=coefficient operator];AppendTo[rows,<|"Coefficient"->coefficient,"Operator"->operator,"Dimension"->row["OperatorDimension"]|>],{row,terms}];
 spurion=If[quadratic===0,None,Symbol["FeAmMatch2`Insert"<>identity<>"`quadraticSource"]];
 If[spurion=!=None,AppendTo[fields,<|"Name"->"quadraticSource","Symbol"->spurion,"Role"->"auxiliary","Mass"->0,"Spin"->0,"Real"->True,"Auxiliary"->True,"ExternalOnly"->True,"BookkeepingDimension"->0|>]];
 prepared=scalarActionTheory[Join[theory,<|"Fields"->fields,"FieldSymbols"->Lookup[fields,"Symbol"],"Parameters"->parameters,"Identity"->theoryIdentity[{theory["Identity"],lag,quadratic,marker}]|>],theory["Lagrangian"]+marker(lag+If[spurion===None,0,spurion quadratic])];
 If[FailureQ[prepared],Throw[prepared,"FM2TheoryStage"]];
 <|"Theory"->prepared,"Marker"->marker,"QuadraticSpurion"->spurion,"CoefficientRules"->rules,"Vertices"->rows,"LocalInsertion"->(lag+quadratic),
  "InsertionCounting"->"Exactly one marker power is selected in the imported integrand before integration."|>
],"FM2TheoryStage"];

(* A double-hard Taylor expansion contains only nonnegative powers of light
   masses/momenta. Skip a whole source branch only when its common prefactor
   already exceeds the requested weight, all other vertices have nonnegative
   lower bounds, and heavy masses carry zero weight. Unknown => keep. *)
hardParameterWeightLowerBound[expression_,weights_Association]:=Module[{s=Unique["sourceWeight"],x,bound},
 x=expression/.KeyValueMap[#1->s^#2 #1&,weights];
 bound=laurentValuation[x,s];If[FailureQ[bound],Missing["UnknownWeight"],bound]
];
hardSourceWeightDecision[source_,vertices_List,theory_,config_]:=Module[{weights,budget,bound,others},
 If[!TrueQ[Lookup[config,"PruneHardSourceWeights",True]],Return[<|"Skip"->False|>]];
 weights=Lookup[config,"HardLightWeights",<||>];budget=Lookup[config,"HardWeightBudget",Missing["NoBudget"]];
 If[!IntegerQ[budget]||!AssociationQ[weights]||!AllTrue[Values[weights],IntegerQ[#]&&#>=0&]||
   AnyTrue[Select[theory["Fields"],#["Role"]==="heavy"&],Lookup[weights,#["Mass"],0]=!=0&],Return[<|"Skip"->False|>]];
 bound=hardParameterWeightLowerBound[source,weights];
 If[!TrueQ[bound>budget],Return[<|"Skip"->False|>]];
 others=hardParameterWeightLowerBound[#["Response"],weights]&/@vertices;
 If[!AllTrue[others,TrueQ[#>=0]&],Return[<|"Skip"->False|>]];
 <|"Skip"->True,"SourceWeightLowerBound"->bound,"WeightBudget"->budget,
   "Reason"->"Common source prefactor exceeds the hard Taylor weight; remaining vertices and propagator expansion cannot lower it."|>
];

integrateInsertionBatch[theory_,export_,process_,orders_,out_,cfg_,stage_,metadata_]:=Module[{batches,records},
 batches=integratedTheoryBatch[theory,export,({process,#}& /@ orders),out,cfg,stage];
 If[FailureQ[batches],Return[batches]];
 records=MapThread[Function[{order,batch},Join[<|"Channel"->process["EFTFields"],"Order"->order,
  "Directory"->batch["Directory"],"Graphs"->batch["Graphs"]|>,metadata]],{orders,batches}];
 <|"Expression"->Expand[Total[(#["LaurentExpression"]& /@ batches)]],"Records"->records|>
];

integrateHeavySourceInsertions[theory_,export_,data_,process_,out_,config_]:=Catch[Module[
 {vertices=data["Base"],linear=data["Linear"],heavy,source,orders,extra,p,total=0,records={},cfg,decision,batch},
 heavy=Select[theory["Fields"],#["Role"]==="heavy"&];
 Do[source=D[linear,field["Symbol"]]/.Thread[theory["FieldSymbols"]->0];If[source===0,Continue[]];
  decision=hardSourceWeightDecision[source/field["Mass"]^2,vertices,theory,config];
  If[TrueQ[decision["Skip"]],
   AppendTo[records,Join[<|"Channel"->process["EFTFields"],"Order"->0,"Graphs"->0,"Insertion"->"zero-momentum-heavy-source","SourceFactor"->ToString[source/field["Mass"]^2,InputForm]|>,decision]];
   Print["Skip heavy source ",process["id"],": weight ",decision["SourceWeightLowerBound"]," > ",decision["WeightBudget"]];Continue[]];
  extra=Append[process["TheoryFields"],field["Symbol"]];
  orders=DeleteDuplicates[#["VertexOrder"]&/@vertexCombinations[vertices,theory["FieldSymbols"],extra,process["loops"]]];
  p=Join[process,<|"id"->(process["id"]<>"-source-"<>StringTake[theoryIdentity[field["Symbol"]],10]),"TheoryFields"->extra,"legs"->Length[extra],"PhysicalExternalCount"->process["legs"]|>];
  cfg=Join[config,<|"InsertionOrder"->0,"IntegrandPrefactor"->source/field["Mass"]^2|>];
  batch=integrateInsertionBatch[theory,export,p,orders,out,cfg,"independent-source-hard",
   <|"Insertion"->"zero-momentum-heavy-source","SourceFactor"->ToString[source/field["Mass"]^2,InputForm]|>];
  If[FailureQ[batch],Throw[batch,"FM2TheoryStage"]];
  total+=batch["Expression"];records=Join[records,batch["Records"]],{field,heavy}];
 <|"Expression"->Expand[total],"Records"->records|>
],"FM2TheoryStage"];

localVertexRows[theory_]:=Module[{channels,rows},
 channels=DeleteDuplicates[Sort/@Select[Lookup[theory["Terms"],"Fields"],Length[#]>0&]];
 rows=Table[With[{momenta=independentExternalMomenta[Length[channel]]},
  <|"Fields"->channel,"Degree"->Length[channel],"Response"->canonicalMomentumPolynomial[ScalarLocalVertex[theory,channel,momenta],momenta]|>],{channel,channels}];
 Select[rows,#["Response"]=!=0&]
];

singleInsertionOrders[base_List,insertions_List,fields_List,external_List,loops_Integer]:=Module[
 {active=Select[base,#["Degree"]>2&],orders={},counts},
 Do[counts=allowedVertexCounts[active,fields,external,loops,{fixed["Fields"]}];
  orders=Join[orders,1+Total[#]&/@counts],{fixed,insertions}];
 Sort[DeleteDuplicates[orders]]
];

(* Coefficient substitutions precede marker extraction. The quadratic source
   is external only and must never enter the ordinary insertion search. *)
insertionVertexData[theory_,marker_Symbol,rules_List]:=Catch[Module[
 {action,base,linear,marked,auxiliary,source=None,quadratic,rows={}},
 action=scalarActionTheory[theory,(theory["Lagrangian"]-freeScalarAction[theory])/.rules];
 If[FailureQ[action],Throw[action,"FM2TheoryStage"]];
 base=scalarActionTheory[theory,action["Lagrangian"]/.marker->0];
 If[FailureQ[base],Throw[base,"FM2TheoryStage"]];
 linear=Coefficient[action["Lagrangian"],marker,1];
 marked=scalarActionTheory[theory,linear];If[FailureQ[marked],Throw[marked,"FM2TheoryStage"]];
 auxiliary=Select[theory["Fields"],TrueQ[Lookup[#,"Auxiliary",False]]&];
 If[Length[auxiliary]>1,Throw[fail["AuxiliarySource","Only one external quadratic bookkeeping source is expected."],"FM2TheoryStage"]];
 If[auxiliary=!={},
  source=First[auxiliary]["Symbol"];
  quadratic=scalarActionTheory[theory,D[linear,source]];If[FailureQ[quadratic],Throw[quadratic,"FM2TheoryStage"]];
  rows=localVertexRows[quadratic]];
 <|"Base"->localVertexRows[base],"Linear"->linear,"Source"->source,"Quadratic"->rows,
   "Ordinary"->Select[localVertexRows[marked],#["Degree"]>2&&(source===None||FreeQ[#["Fields"],source])&]|>
],"FM2TheoryStage"];

integrateQuadraticInsertions[theory_,export_,data_,process_,out_,config_]:=Module[
 {source=data["Source"],orders,extra,p},
 If[source===None,Return[<|"Expression"->0,"Records"->{}|>]];
 orders=singleInsertionOrders[data["Base"],data["Quadratic"],DeleteCases[theory["FieldSymbols"],source],process["TheoryFields"],process["loops"]];
 extra=Append[process["TheoryFields"],source];p=Join[process,<|"id"->(process["id"]<>"-quadratic"),"TheoryFields"->extra,"legs"->Length[extra],"PhysicalExternalCount"->process["legs"]|>];
 integrateInsertionBatch[theory,export,p,orders,out,config,"independent-quadratic-hard",
  <|"Insertion"->"external-zero-momentum-quadratic-source"|>]
];
