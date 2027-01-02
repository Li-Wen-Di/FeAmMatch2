(* External channels and vertex combinations are derived from action metadata. *)
ClearAll[theoryVertices,vertexCombinations,planTheoryMatching];
fieldCompatibilityComponents[instances_List,allowed_List]:=Module[{remaining=Range[Length[instances]],reached,next,count=0},
 While[remaining=!={},count++;reached={First[remaining]};
  Do[next=Union[reached,Select[remaining,Function[i,AnyTrue[reached,Intersection[instances[[i]],instances[[#]],allowed]=!={}&]]]];
   If[next===reached,Break[]];reached=next,{Length[instances]}];remaining=Complement[remaining,reached]];count
];
connectedVertexContentQ[instances_List,external_List]:=Module[{types,internal,active},
 If[Length[instances]<=1,Return[True]];types=DeleteDuplicates[Flatten[instances]];
 internal=Association[Table[f->(Count[Flatten[instances],f]-Count[external,f]),{f,types}]];
 active=Select[types,internal[#]>=2&];
 (* After deleting any set of field species, its available propagators must
    be numerous enough to connect the remaining compatibility components.
    This necessary spanning-tree bound also catches disconnected allocations
    that pass pairwise compatibility but lack enough ports of one species. *)
 AllTrue[Subsets[active],Function[removed,
   Total[(internal[#]/2)&/@removed]>=fieldCompatibilityComponents[instances,Complement[active,removed]]-1]]
];
theoryVertices[theory_]:=Module[{interaction=interactionTheory[theory]},
 If[FailureQ[interaction],interaction,localVertexRows[interaction]]
];
(* A fixed insertion contributes ports and valence, but is not an enumerated vertex. *)
allowedVertexCounts[active_List,fields_List,external_List,loops_Integer,fixed_List:{}]:=Module[
 {rhs=2loops+Length[external]-2-Total[Length[#]-2&/@fixed],legs,excess,instances,remaining},
 If[rhs<0||active==={}&&fixed==={},Return[{}]];
 legs=Lookup[active,"Fields",{}];excess=Lookup[active,"Degree",{}]-2;
 Select[Tuples[Range[0,Floor[rhs/#]]&/@excess],Function[counts,
  Total[counts*excess]===rhs&&(
   instances=Join[Flatten[MapThread[ConstantArray[#2,#1]&,{counts,legs}],1],fixed];
   remaining=Counts[Flatten[instances]];
   AllTrue[fields,Function[f,With[{n=Lookup[remaining,f,0]-Count[external,f]},n>=0&&EvenQ[n]]]]&&
    connectedVertexContentQ[instances,external])]]
];
vertexCombinations[vertices_List,allFields_List,external_List,loops_Integer]:=Module[{active,combinations},
 active=Select[vertices,#["Degree"]>2&];
 combinations=allowedVertexCounts[active,allFields,external,loops];
 Map[<|"Counts"->#,"Vertices"->Lookup[active,"Fields"],"VertexOrder"->Total[#]|>&,combinations]
];
(* An order-h mass threshold can consume two powers of light mass in the
   one-loop coefficients, but cannot remove powers of external momentum.
   The pole response needs the corresponding tree vertices separately. *)
matchingPrecision[request_]:=Module[{d=request["MaxDimension"],loops=request["Loops"],depth},
 depth=Max[0,loops-1];
 <|"TargetDimension"->d,"ConversionDimension"->d,
   "CountertermTreeDimension"->d+2 depth,"CouplingWeight"->d-4+2 depth,
   "OneLoopExtraWeight"->2 depth,"OneLoopEpsilonOrder"->depth,
   "UVPoleEpsilonOrder"->If[request["Tadpole"]==="heavy_tadpole_free",0,-1],
   "EFTPoleEpsilonOrder"->-1|>
];

channelPrecision[budget_,legs_,derivatives_,loop_]:=Module[{cap,extra},
 cap=Max[derivatives,budget["TargetDimension"]-legs];
 extra=If[loop===1,budget["OneLoopExtraWeight"],0];
 <|"momentum_cap"->cap,"taylor_order"->cap+extra,
   "zero_external_for_mass_expansion"->(cap===0),
   "coefficient_weight_limit"->budget["TargetDimension"]-legs,
   "epsilon_order"->If[loop===1,budget["OneLoopEpsilonOrder"],0]|>
];

(* One-loop pole probes and insertions use final external precision. Their
   epsilon targets are supplied by the counterterm stage. *)
countertermProcesses[plan_]:=Map[Function[p,Join[p,<|"taylor_order"->p["momentum_cap"],
 "epsilon_order"->0|>]],Select[plan["tasks"],#["loops"]===1&]];

(* Audit channels independently of the supplied EFT. The classical action
   tests tree coverage modulo IBP. At loop level, species conservation and
   connectivity give necessary, not sufficient, conditions for a hard graph. *)
checkGreenCoverage[task_,vertices_,response_]:=Catch[Module[
 {uv=task["UV"],eft=task["EFT"],req=task["Request"],channels=response["Channels"],light,heavy,tree,missing,uvFields,possible,counts,soft},
 tree=matchTreeWithResponse[task,response];If[FailureQ[tree],Throw[tree,"FM2TheoryStage"]];
 soft=checkSoftInteractions[task,tree["Lagrangian"],"Tree"];
 If[FailureQ[soft],Throw[soft,"FM2TheoryStage"]];
 If[req["Loops"]===0,Return[True]];
 light=Sort[eft["FieldSymbols"]];
 heavy=Lookup[Select[uv["Fields"],#["Role"]==="heavy"&],"Symbol"];
 missing=Complement[Flatten[Table[Sort/@(Flatten[MapThread[ConstantArray,{light,#}]]&/@
   FrobeniusSolve[ConstantArray[1,Length[light]],n]),{n,1,req["MaxDimension"]}],1],channels];
 Do[
  uvFields=ch/.task["LightFieldMap"];
  Do[
   possible=vertexCombinations[vertices,uv["FieldSymbols"],uvFields,loop];
   If[AnyTrue[possible,Function[row,counts=Pick[row["Vertices"],(#>0&)/@row["Counts"]];
       Intersection[Flatten[counts],heavy]=!={}]],
    Throw[Failure["MissingGreenChannel",<|"MessageTemplate"->"The Green basis omits a possible UV loop channel with internal heavy lines. Include the channel or establish its absence before matching.",
     "ExternalFields"->ch,"LoopOrder"->loop|>],"FM2TheoryStage"]],
   {loop,req["Loops"]}],{ch,missing}];
 True
],"FM2TheoryStage"];

planTheoryMatching[task_]:=Catch[Module[{uv=task["UV"],eft=task["EFT"],request=task["Request"],response,vertices,tasks={},loops,budget,external,uvExternal,combinations,orders,channelId,derivativeOrder,coverage},
 response=BuildOperatorResponses[eft];If[FailureQ[response],Throw[response,"FM2TheoryStage"]];
 If[response["Rank"]<Length[response["Coefficients"]],Throw[Failure["EFTDependentBasis",<|"MessageTemplate"->"The supplied Green basis has undetermined coefficient combinations.","NullSpace"->response["NullSpace"],"Coefficients"->response["Coefficients"]|>],"FM2TheoryStage"]];
 vertices=theoryVertices[uv];If[FailureQ[vertices],Throw[vertices,"FM2TheoryStage"]];loops=request["Loops"];budget=matchingPrecision[request];
 (* Auxiliary higher-dimensional tasks contain tree-induced operators only. *)
 If[request["MaxDimension"]<=6,
  coverage=checkGreenCoverage[task,vertices,response];
  If[FailureQ[coverage],Throw[coverage,"FM2TheoryStage"]]];
 Do[
  external=channel;uvExternal=external/.task["LightFieldMap"];
  channelId=StringTake[theoryIdentity[fieldName/@external],16];
  derivativeOrder=Max[0,Sequence@@Lookup[Select[response["Rows"],#["ExternalFields"]===external&],"MomentumDegree"]];
  Do[
   combinations=vertexCombinations[vertices,uv["FieldSymbols"],uvExternal,loop];orders=Sort[DeleteDuplicates[Lookup[combinations,"VertexOrder"]]];
   AppendTo[tasks,Join[<|"id"->("channel-"<>channelId<>"-L"<>ToString[loop]),"ChannelIdentity"->channelId,"EFTFields"->external,"UVFields"->uvExternal,
    "external_fields"->(fieldName/@uvExternal),"loops"->loop,"legs"->Length[external],"momentum_order"->derivativeOrder,
    "generator_vertex_orders"->orders,"vertex_combinations"->combinations,"matching_object"->"1LPI","off_shell"->True|>,
    channelPrecision[budget,Length[external],derivativeOrder,loop]]],{loop,0,loops}],{channel,response["Channels"]}];
 <|"Schema"->"feammatch2.matching-plan.v2","TaskIdentity"->task["Identity"],"Response"->response,"Precision"->budget,"tasks"->tasks,
  "UVVertices"->vertices,"Scope"->"Real scalar component actions; response-driven channels and nonquadratic UV vertex combinations. Quadratic counterterm vertices are separately budgeted insertions.",
  "Identity"->theoryIdentity[{task["Identity"],tasks,response["Identity"]}]|>
],"FM2TheoryStage"];
PlanMatching[task_Association/;Lookup[task,"Schema",""]==="feammatch2.matching-task.v2"]:=planTheoryMatching[task];

prepareTheoryGenerationTask[theory_Association,export_Association,task_Association,vertexOrder_Integer,output_String,configuration_Association,derivativeFree_]:=Catch[Module[
 {config=configuration,external,light,card,modelRoot,zeroEligible,zeroExternal,compress},
 external=task["TheoryFields"]/.export["Aliases"]["Fields"];
 light=Lookup[Select[theory["Fields"],#["Role"]==="light"&],"Symbol"]/.export["Aliases"]["Fields"];
 If[external==={},Throw[fail["ProcessFields","Declare external fields for the generated theory task."],"FM2TheoryStage"]];
 zeroExternal=task["momentum_order"]===0&&
  (Lookup[task,"taylor_order",task["momentum_order"]]===0||TrueQ[Lookup[task,"zero_external_for_mass_expansion",False]]);
 zeroEligible=zeroExternal&&derivativeFree;
 compress=zeroEligible&&TrueQ[Lookup[config,"ZeroMomentumCompression",True]];
 card=<|"model_name"->"TheoryUFO","unitary_gauge"->False,"DropTadpole"->False,"DropWFcorrection"->False,"fm2_include_local_contacts"->True,
  "n_loop"->task["loops"],"QCDCT_order"->0,"Amp_QCD_order"->0,"Amp_QED_order"->vertexOrder,"Amp_SPC_order"->0,
  "Amp_Min_Ep_Xpt"->-4,"Amp_Max_Ep_Xpt"->2,"incoming"->{SymbolName[First[external]]},"outgoing"->(SymbolName/@Rest[external]),
  "couplingfactor"->"1","momentum_symmetry"->{},"color_symmetry"->{},"fm2_light_fields"->(SymbolName/@light),
  "fm2_auxiliary_external_fields"->(SymbolName/@((#["Symbol"]&/@Select[theory["Fields"],TrueQ[Lookup[#,"Auxiliary",False]]&])/.export["Aliases"]["Fields"])),
  "fm2_external_only_fields"->(SymbolName/@((#["Symbol"]&/@Select[theory["Fields"],TrueQ[Lookup[#,"ExternalOnly",False]]&])/.export["Aliases"]["Fields"])),
  "fm2_tadpole_free"->TrueQ[Lookup[config,"TadpoleFree",False]],"fm2_zero_momentum_compression"->compress,
  "fm2_zero_boundary_vertices"->{},"fm2_max_zero_vertices"->Lookup[config,"MaxZeroVertices",0]|>;
 (* Setting external momenta to zero is exact for Taylor order zero even
    with derivative vertices. Graph compression has the stricter separate
    condition because its isomorphism labels do not encode derivative rays. *)
 config=Join[config,<|"ZeroExternalForPotentialTasks"->zeroExternal|>];
 (* The common generator searches output/models; export is required there. *)
 modelRoot=ExpandFileName[FileNameJoin[{output,"models"}]];
 If[ExpandFileName[export["Directory"]]=!=modelRoot,Throw[fail["TheoryModelDirectory","Export the UFO into this theory output's models directory before generation."],"FM2TheoryStage"]];
 prepareOffshellTask[theory,card,output,task,vertexOrder,config]
],"FM2TheoryStage"];

GenerateTheoryTask[theory_Association,export_Association,task_Association,vertexOrder_Integer,output_String,configuration_Association]:=Module[{results},
 results=generateTheoryBatch[theory,export,{{task,vertexOrder}},output,configuration,"GenerateTask"];
 If[FailureQ[results],results,First[results]]
];

PlanMatching[___]:=fail["MatchingTask","Create a matching task with CreateMatchingTask before planning."];
