(* Independent, exact checks without cached graphs or stored matching results. *)
$HistoryLength=0;
root=DirectoryName[$InputFileName,2];
Get[FileNameJoin[{root,"src","wolfram","FeAmMatch2.wl"}]];
Begin["FeAmMatch2`Private`"];
requirePhysics[label_,ok_]:=(Print[label,"  ",TrueQ[ok]];If[!TrueQ[ok],Exit[1]]);
input[n_]:=FileNameJoin[{Global`root,"example","example"<>ToString[n],"input"}];
eft=LoadEFTModel[input[1]<>"/EFTGreen.fr"];
uv=LoadUVModel[input[1]<>"/UV.fr"];
uv2=LoadUVModel[input[2]<>"/UV.fr"];
f=First[eft["FieldSymbols"]];
{m,z,b,q,d,c}=eft["WilsonCoefficients"];
task=CreateMatchingTask[uv,eft,<|"Loops"->0|>];
tree=MatchTheoryTree[task];
requirePhysics["classical action",AssociationQ[tree]];
(* The evidence file must reconstruct the public association with a plain Get. *)
Module[{dir=CreateDirectory[],first,full,file,save,distinct},
 first=<|"LocalPoleData"-><|"Action"->1/eps|>,"UVRenormalization"-><|"Records"->{"uv-probe"}|>|>;
 full=<|"Stage"->"two_loop_green_complete","OneLoop"->first,
   "UVTreeCounterterms"-><|"UV"->first["UVRenormalization"],"OneLoop"->7|>,
   "LocalDirectionData"->first["LocalPoleData"],"TwoLoopLaurentRules"->{m->1/eps^2}|>;
 save[data_]:=writeResultArtifact[dir,"loop-evidence",data];
 file=save[full];
 requirePhysics["single serialized UV record",StringCount[Import[file,"Text"],"uv-probe"]===1];
 requirePhysics["standalone loop evidence round trip",Get[file]===full&&
   Import[dir<>"/loop-evidence.identity.json","RawJSON"]["sha256"]===toolHash[file]];
 distinct=Join[full,<|"LocalDirectionData"-><|"Action"->2/eps|>|>];
 requirePhysics["independent direction survives serialization",Get[save[distinct]]===distinct];
 requirePhysics["one-loop evidence round trip",Get[save[first]]===first];
 DeleteDirectory[dir,DeleteContents->True]];
(* An absent marker must keep the full integrand. Source attachments select
   marker power zero, whereas ordinary insertions select its linear term. *)
Block[{ImportScalarAmplitude,EvaluateHardAmplitude},
 Module[{dir=CreateDirectory[],probe,settings,tag,card,ordinary,linear,source},
  card=<|"n_loop"->0,"ext_mom_list"->{"p1","p2"},"source_file"->"probe","source_sha256"->"test"|>;
  Export[dir<>"/amplitudes.json",<|"schema"->"feammatch2.feamgen.v1","amplitudes"->{card}|>,"RawJSON"];
  ImportScalarAmplitude[_,_]:=3+5 tag+7 tag^2;
  EvaluateHardAmplitude[expr_,___]:=<|"Expression"->expr|>;
  probe[settings_]:=IntegrateTheoryTask[uv,<|"Aliases"-><|"Parameters"->{}|>|>,<|"Directory"->dir|>,
    <|"loops"->0,"legs"->2,"momentum_order"->0|>,settings]["Integrand"];
  ordinary=probe[<||>];linear=probe[<|"InsertionSymbol"->tag|>];
  source=probe[<|"InsertionSymbol"->tag,"InsertionOrder"->0,"IntegrandPrefactor"->2|>];
  DeleteDirectory[dir,DeleteContents->True];
  requirePhysics["unmarked amplitude retains all terms",ordinary===3+5 tag+7 tag^2];
  requirePhysics["linear marker and source prefactor",linear===5&&source===6]]];
(* Inspect the generated cards for two vertex orders in one batch. Zero
   external momenta alone do not authorize compression of derivative vertices. *)
Block[{prepareOffshellTask,runGenerationBatches},
 Module[{cards,taskCard,export},
  prepareOffshellTask[_,card_,_,_,_,cfg_]:={card["fm2_zero_momentum_compression"],cfg["ZeroExternalForPotentialTasks"]};
  runGenerationBatches[batch_,_,_]:=batch;
  export=<|"Aliases"-><|"Fields"->{}|>,"Directory"->ExpandFileName["models"]|>;
  cards[theory_,n_,options_:<||>]:=Module[{legs=ConstantArray[First[theory["FieldSymbols"]],2]},
   taskCard=<|"TheoryFields"->legs,"legs"->2,"loops"->1,"momentum_order"->n|>;
   generateTheoryBatch[theory,export,{{taskCard,1},{taskCard,2}},Directory[],options,"Probe"]];
  requirePhysics["potential compression disabled independently",cards[uv,0,<|"ZeroMomentumCompression"->False|>]===ConstantArray[{False,True},2]];
  requirePhysics["compression shared across potential batches",cards[uv,0]===ConstantArray[{True,True},2]];
  requirePhysics["derivative vertices block compression",cards[eft,0]===ConstantArray[{False,True},2]];
  requirePhysics["momentum-dependent process retains momenta",cards[uv,2]===ConstantArray[{False,False},2]]]];
Module[{vertices=theoryVertices[uv],heavy,light,leg,channelsNeeded,processes},
 heavy=SelectFirst[uv["Fields"],#["Role"]==="heavy"&]["Symbol"];
 light=SelectFirst[uv["Fields"],#["Role"]==="light"&]["Symbol"];
 requirePhysics["free kernel removed exactly once",vertices===localVertexRows[interactionTheory[uv]]&&
   AllTrue[vertices,#["Degree"]>2&]];
 leg[fields_]:=<|"Degree"->Length[fields],"Fields"->fields|>;
 requirePhysics["disconnected fixed insertion excluded",
   singleInsertionOrders[{leg[{heavy,heavy,heavy,heavy}]},{leg[{light,light}]},{heavy,light},{light,light},1]==={}];
 requirePhysics["repeated fixed vertices do not double count",
   singleInsertionOrders[{leg[{heavy,heavy,light,light}]},ConstantArray[leg[{heavy,heavy}],2],{heavy,light},{light,light},1]==={2}];
 channelsNeeded={{heavy},{heavy,heavy},{light,light},{light,light,light,light}};
 Block[{theoryVertices},
  theoryVertices[_]:=Failure["RepeatedEnumeration",<||>];
  processes=diagramProcess[uv,vertices,#,<||>,"1PI",1]&/@channelsNeeded];
 requirePhysics["pole channels share a precomputed vertex list",
  Lookup[processes,"generator_vertex_orders"]==={{1},{1,2},{1,2},{2,3,4}}]];
(* Exercise real insertion planning without launching FORM. Encode the requested
   vertex order in the mock batch so each recorded order can be checked. *)
Block[{integratedTheoryBatch,order="sentinel"},
 Module[{heavy,light,prepared,interaction,process,cfg,result,orders},
  heavy=SelectFirst[uv["Fields"],#["Role"]==="heavy"&]["Symbol"];
  light=SelectFirst[uv["Fields"],#["Role"]==="light"&]["Symbol"];
  prepared=PrepareInsertionTheory[uv,heavy+heavy^2+light^4];
  requirePhysics["coefficient substitutions precede vertex enumeration",
    insertionVertexData[prepared["Theory"],prepared["Marker"],Thread[Lookup[prepared["Vertices"],"Coefficient"]->0]]["Ordinary"]==={}];
  interaction=insertionVertexData[prepared["Theory"],prepared["Marker"],{}];
  requirePhysics["marker excluded from ordinary vertices",
    FreeQ[interaction["Ordinary"],prepared["QuadraticSource"]]&&Lookup[interaction["Quadratic"],"Degree"]==={2}];
  requirePhysics["single fixed contact with empty base",
    singleInsertionOrders[{},interaction["Quadratic"],{heavy},{heavy,heavy},0]==={1}&&
    vertexCombinations[{},{heavy},{heavy,heavy},0]==={}];
  requirePhysics["fixed vertex parity and negative budget",
    singleInsertionOrders[{},interaction["Quadratic"],{heavy,light},{heavy,light},0]==={}&&
    singleInsertionOrders[{},interaction["Quadratic"],{heavy},{heavy},0]==={}];
  requirePhysics["linear and quadratic weights retained",
    (Coefficient[interaction["Linear"],heavy,1]/.prepared["CoefficientRules"])===1&&
    (First[interaction["Quadratic"]]["Response"]/.prepared["CoefficientRules"])===2];
  process=<|"id"->"probe","TheoryFields"->{light,light},"EFTFields"->{f,f},"legs"->2,"loops"->1|>;
  cfg=<|"InsertionSymbol"->prepared["Marker"]|>;
  integratedTheoryBatch[_,_,jobs_,_,options_,stage_]:=Module[{probe=First[First[jobs]]},
   requirePhysics[stage<>" external field and momentum routing",
    probe["PhysicalExternalCount"]===process["legs"]&&probe["legs"]===process["legs"]+1&&
     Most[probe["TheoryFields"]]===process["TheoryFields"]];
   requirePhysics[stage<>" marker order and source weight",
    If[stage==="independent-source-hard",options["InsertionOrder"]===0&&(options["IntegrandPrefactor"]/.prepared["CoefficientRules"])===1/SelectFirst[uv["Fields"],#["Role"]==="heavy"&]["Mass"]^2,
     stage==="independent-quadratic-hard"&&options===cfg]];
   (<|"LaurentExpression"->Last[#],"Graphs"->1,"Directory"->ToString[Last[#]]|>&/@jobs)];
  integratedTheoryBatch[_,_,{},_,_,_]:={};
  requirePhysics["empty insertion batch",integrateInsertionBatch[uv,<||>,process,{},"",cfg,"empty",<||>]===<|"Expression"->0,"Records"->{}|>];
  Do[
   result=integrate[prepared["Theory"],<||>,interaction,process,"",cfg];
   orders=Lookup[result["Records"],"Order"];
   requirePhysics[SymbolName[integrate]<>" orders and sum",Length[orders]>1&&
    ToString/@orders===Lookup[result["Records"],"Directory"]&&Total[orders]===result["Expression"]];
   requirePhysics[SymbolName[integrate]<>" preserves order",order==="sentinel"];
   requirePhysics[SymbolName[integrate]<>" physical fields and graphs",
    AllTrue[result["Records"],#["Channel"]==={f,f}&&#["Graphs"]===1&]],
   {integrate,{integrateHeavySourceInsertions,integrateQuadraticInsertions}}]
 ]];
Block[{integratedTheoryBatch},
 integratedTheoryBatch[___]:=Failure["BatchProbe",<||>];
 requirePhysics["insertion failure propagates",MatchQ[integrateInsertionBatch[uv,<||>,<||>,{1},"",<||>,"probe",<||>],Failure["BatchProbe",_]]]];
Module[{pair=First[task["LightFieldMap"]],rules},
 rules=buildCleanExportRules[{First[pair],Last[pair]},task];
 requirePhysics["export merges the matched light fields",ListQ[rules]&&
  (First[pair]/.rules)===(Last[pair]/.rules) && Context[Evaluate[Last[pair]/.rules]]==="Global`"]];
response=BuildOperatorResponses[eft];
template=Association[Table[theoryChannelKey[fields]-><|"ExternalFields"->fields,
 "Momenta"->independentExternalMomenta[Length[fields]]|>,{fields,response["Channels"]}]];
channels[action_]:=actionTheoryChannels[eft,action,template];

(* Z versus 1+dZ, and a nonzero fixed piece of the quartic. *)
affine=LoadEFTModel[Join[eft,<|"Lagrangian"->(eft["Lagrangian"]/.{z->1+z,q->q+1/7})|>]];
affineTask=CreateMatchingTask[uv,affine,<|"Loops"->0|>];
affineTree=MatchTheoryTree[affineTask];
projected=projectTreeAmplitudes[affine,channels[tree["Lagrangian"]]];
requirePhysics["affine projection agrees with classical matching",
 AssociationQ[projected]&&AssociationQ[affineTree]&&
 AllTrue[Expand[projected["Values"]-(Last/@affineTree["Rules"])],#===0&]];
requirePhysics["tree kinetic offset and full action",
 (z/.projected["Rules"])===0&&scalarLocalRows[eft,projected["Lagrangian"]-tree["Lagrangian"]]==={}];
loop=ProjectTheoryAmplitudes[affine,channels[3 D[eft["Lagrangian"],z]-2 D[eft["Lagrangian"],q]]];
Module[{plan=PlanMatching[affineTask],known,explicit,found,dir},
 known=Expand[affine["Lagrangian"]/.Thread[affine["WilsonCoefficients"]->0]];
 explicit=ProjectTheoryAmplitudes[affine,channels[tree["Lagrangian"]],known];
 requirePhysics["known action and affine response agree",explicit["Rules"]===projected["Rules"]];
 requirePhysics["reject mismatched Green response",MatchQ[
  projectWithResponse[eft,channels[tree["Lagrangian"]],0,plan["Response"]],Failure["ResponseTheory",_]]];
 dir=CreateDirectory[];
 Block[{PlanMatching,BuildOperatorResponses,ComputeTheoryAmplitudes},
  PlanMatching[___]:=Failure["UnexpectedReplan",<||>];
  BuildOperatorResponses[___]:=Failure["UnexpectedRebuild",<||>];
  ComputeTheoryAmplitudes[_,0,_,_]:=<|"Channels"->channels[tree["Lagrangian"]-
    (freeScalarAction[Join[uv,<|"Fields"->Select[uv["Fields"],#["Role"]==="light"&]|>]]/.(Reverse/@task["LightFieldMap"]))],"Records"->{}|>;
  found=diagramTreeMatching[affineTask,dir,<||>,plan]];
 DeleteDirectory[dir,DeleteContents->True];
 requirePhysics["tree uses supplied plan and response",AssociationQ[found]&&found["Rules"]===projected["Rules"]]];
requirePhysics["loop projection has no tree offset",({z,q}/.loop["Rules"])==={3,-2}];

(* Deleting all six-leg structures leaves a full-rank response on the other
   channels. UV1 has tree exchange, UV2 first generates phi^6 at one loop. *)
short=LoadEFTModel[Join[eft,<|"Lagrangian"->(eft["Lagrangian"]/.c->0),
 "WilsonCoefficients"->DeleteCases[eft["WilsonCoefficients"],c]|>]];
requirePhysics["incomplete but independent",TrueQ[CheckLinearDependence[short]["Independent"]]];
requirePhysics["missing tree channel",MatchQ[PlanMatching[CreateMatchingTask[uv,short,<|"Loops"->0|>]],Failure["GreenCoverage",_]]];
requirePhysics["no false missing tree channel",AssociationQ[PlanMatching[CreateMatchingTask[uv2,short,<|"Loops"->0|>]]]];
badPlan=PlanMatching[CreateMatchingTask[uv2,short,<|"Loops"->1|>]];
requirePhysics["missing loop channel",MatchQ[badPlan,Failure["MissingGreenChannel",_]]&&
 badPlan["LoopOrder"]===1&&badPlan["ExternalFields"]===ConstantArray[f,6]];

(* Pure phi^4 test. A local shift cannot be detected by pole subtraction
   alone. Inject it before the actual two-loop projection. *)
spec=CreateMatchingTask[uv2,eft,<|"Loops"->2|>];
eps=modelSymbol["eps"];
wc=eft["WilsonCoefficients"];
ops=D[eft["Lagrangian"],#]&/@wc;
mass=First[Select[uv2["Fields"],#["Role"]==="light"&]]["Mass"]^2;
dirs=Thread[wc->Table[Unique["direction"],{Length[wc]}]];
baseRules={m->mass,q->g};
ct1=(m q ops[[1]]/2+3 q^2 ops[[4]]/2)/eps;
data=<|"Channels"->channels[-ct1/.baseRules],"PoleDirections"->dirs,
 "DirectionAction"->((D[ct1,m](m/.dirs)+D[ct1,q](q/.dirs))/.baseRules)|>;
one=<|"LocalPoleData"->data,"Tree"-><|"Lagrangian"->mass ops[[1]]+ops[[2]]+g ops[[4]]|>|>;
ct2=mass g^2 (1/(2 eps^2)-1/(4 eps)) ops[[1]]-g^2 ops[[2]]/(24 eps)+
    g^3 (9/(4 eps^2)-3/(2 eps)) ops[[4]];
audit[shift_]:=auditTwoLoopChannels[eft,channels[ct2+shift+7 ops[[4]]],eps,
 Function[ct,checkPoleConsistency[spec,one,ct,eps]]];
good=audit[0];
If[FailureQ[good],Print[good//InputForm]];
requirePhysics["double pole and physical beta",AssociationQ[good]&&
 Lookup[good["Checks"],{"DoublePoleEquation","PhysicalSinglePoleRGE"}]==={"passed","passed"}&&
 (q/.good["Projection"]["Rules"])===7];
requirePhysics["wrong local double pole rejected",MatchQ[audit[ops[[4]]/eps^2],Failure["DoublePoleMismatch",_]]];
Do[requirePhysics["wrong local single pole rejected "<>ToString[j],
 MatchQ[audit[ops[[j]]/eps],Failure["PhysicalSinglePoleMismatch",_]]],{j,6}];
requirePhysics["incomplete direction data rejected",FailureQ[checkDoublePoles[spec,Join[data,<|"PoleDirections"->{}|>],good["Counterterms"],eps]]];
End[];
Exit[0];
