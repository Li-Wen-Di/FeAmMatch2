(* UV hard matching with explicit one-loop UV and EFT pole graphs. Overall
   two-loop EFT poles are inferred along this matching trajectory, not
   advertised as a universal two-loop EFT renormalization function. *)
MatchTheoryOneLoop[task_Association,directory_String,configuration_Association]:=
 oneLoopWithPlan[task,directory,configuration,PlanMatching[task]];
oneLoopWithPlan[task_,directory_,configuration_,plan_,keepInsertion_:False]:=Catch[Module[
 {eft=task["EFT"],out=ExpandFileName[directory],cfg=configuration,prepared,result,budget,extra,tree,aux,ctask,ceft,ctree,
  processes,uvRaw,poleData,uvRenormalization,uvCounter,treeCounter,total=<||>,hard=<||>,cap,momenta,channel,key,raw,ct,lp,project,poles,eps=modelSymbol["eps"]},
 cfg=Join[cfg,<|"TadpoleFree"->(Lookup[task["Request"],"Tadpole","MSbar"]==="heavy_tadpole_free")|>];
 If[!DirectoryQ[out],CreateDirectory[out,CreateIntermediateDirectories->True]];
 If[FailureQ[plan],Throw[plan,"FM2TheoryStage"]];
 tree=Lookup[cfg,"DiagramTree",Automatic];
 If[tree===Automatic,tree=diagramTreeMatching[task,out<>"/tree",cfg,plan]];
 If[FailureQ[tree],Throw[tree,"FM2TheoryStage"]];
 budget=plan["Precision"];extra=budget["OneLoopExtraWeight"];
 cfg=Join[cfg,<|"AuxiliaryLightWeight"->extra,"EpsilonOrder"->budget["OneLoopEpsilonOrder"]|>];
 aux=If[extra>0,BuildAuxiliaryGreenBasis[task,budget["CountertermTreeDimension"]],None];If[FailureQ[aux],Throw[aux,"FM2TheoryStage"]];
 ctask=If[extra>0,aux["Task"],task];ceft=ctask["EFT"];ctree=If[extra>0,diagramTreeMatching[ctask,out<>"/auxiliary-tree",cfg],tree];
 If[FailureQ[ctree],Throw[ctree,"FM2TheoryStage"]];
 If[extra>0,aux=Join[aux,<|"Tree"->ctree|>]];
 processes=countertermProcesses[plan];
 uvRenormalization=timedStage["UVActionCounterterms",diagramUVActionCounterterms[task,plan["UVVertices"],out<>"/uv-poles",cfg]];
 If[FailureQ[uvRenormalization],Throw[uvRenormalization,"FM2TheoryStage"]];uvCounter=uvRenormalization["OneLoop"];
 uvRaw=timedStage["UVOneLoopAmplitudes",ComputeTheoryAmplitudes[task,1,out<>"/UV",
   Join[cfg,<|"Processes"->Select[plan["tasks"],#["loops"]===1&]|>]]];If[FailureQ[uvRaw],Throw[uvRaw,"FM2TheoryStage"]];
 poleData=timedStage["EFTOneLoopPoleDiagrams",diagramEFTCounterterms[task,ceft,ctree["Rules"],processes,
  out<>"/eft-poles",Join[cfg,<|"MaxCouplingWeight"->budget["CouplingWeight"]|>],plan["Response"]]];
 If[FailureQ[poleData],Throw[poleData,"FM2TheoryStage"]];
 prepared=PrepareInsertionTheory[task["UV"],uvCounter];If[FailureQ[prepared],Throw[prepared,"FM2TheoryStage"]];
 treeCounter=timedStage["OneLoopTreeCounterterm",diagramUVTreeCounterterm[task,prepared,processes,out<>"/uv-ct-tree",cfg]];
 If[FailureQ[treeCounter],Throw[treeCounter,"FM2TheoryStage"]];
 Do[channel=uvRaw["Channels"][key];momenta=channel["Momenta"];cap=channel["Process"]["momentum_cap"];
  raw=matchingWeightTruncate[channel["Expression"],task,Most[momenta],Length[channel["ExternalFields"]],extra,cap];
  ct=matchingWeightTruncate[treeCounter["Channels"][key]["Expression"],task,Most[momenta],Length[channel["ExternalFields"]],extra,cap];
  lp=matchingWeightTruncate[poleData["Channels"][key]["Expression"],task,Most[momenta],Length[channel["ExternalFields"]],extra,cap];
  AssociateTo[hard,key->Join[channel,<|"Expression"->Expand[raw+ct]|>]];
  AssociateTo[total,key->Join[channel,<|"Expression"->Expand[raw+ct+lp]|>]],{key,Keys[uvRaw["Channels"]]}];
 project=timedStage["OneLoopProjection",projectWithResponse[eft,total,0,plan["Response"]]];If[FailureQ[project],Throw[project,"FM2TheoryStage"]];poles=Factor[theoryPolePart[#,eps]]&/@project["Values"];
 If[AnyTrue[poles,#=!=0&],Throw[Failure["OneLoopHardPoleResidual",<|"MessageTemplate"->"UV hard poles do not agree with the explicit UV and EFT one-loop counterterms.","Residuals"->poles|>],"FM2TheoryStage"]];
 writeResultArtifact[out,"uv-bare",uvRaw];writeResultArtifact[out,"uv-hard-action",hard];writeResultArtifact[out,"assembled-channels",total];
 result=<|"Stage"->"one_loop_green_complete","Method"->"UVHardMSbar","Tree"->tree,"OneLoopLaurentRules"->project["Rules"],"OneLoopLagrangian"->project["Lagrangian"],"Projection"->project,
  "UVAmplitudes"->uvRaw,"UVHardChannels"->hard,"LocalPoleData"->poleData,"UVActionCounterterm"->uvCounter,
  "UVRenormalization"->uvRenormalization,"PoleResiduals"->poles,
  "UVTreeOneLoopCounterterm"->treeCounter,"AuxiliaryLightWeight"->extra,"AuxiliaryBasis"->aux,"ExternalEFTGraphGeneration"->True|>;
 If[keepInsertion,{result,prepared},result]
],"FM2TheoryStage"];

(* Work on the assembled Laurent channels. The overall local counterterm is
   inferred here, so its subtraction is a consistency check only. *)
auditTwoLoopChannels[eft_,shifted_,eps_,verify_:None,response_:Automatic]:=Catch[Module[
 {matrix=If[response===Automatic,BuildOperatorResponses[eft],response],inferred,ctProject,local,subtracted,poles,finite,project,coefficients,checks=<||>},
 If[!AllTrue[Values[shifted],PolynomialQ[Expand[eps^2 #["Expression"]],eps]&],
  Throw[fail["TwoLoopLaurentOrder","Expected Laurent polynomials with at most double poles."],"FM2TheoryStage"]];
 inferred=transformTheoryChannels[shifted,Function[c,theoryPolePart[c["Expression"],eps]]];
 ctProject=timedStage["TwoLoopCountertermProjection",projectWithResponse[eft,inferred,0,matrix]];
 If[FailureQ[ctProject],Throw[ctProject,"FM2TheoryStage"]];
 coefficients=Factor/@ctProject["Values"];
 If[!FreeQ[coefficients,_Log|_Clausen2],
  Throw[Failure["NonlocalHardCounterterm",<|"MessageTemplate"->"The projected poles retain logarithms or Clausen functions.","Rules"->ctProject["Rules"]|>],"FM2TheoryStage"]];
 If[verify=!=None,checks=verify[ctProject];If[FailureQ[checks],Throw[checks,"FM2TheoryStage"]]];
 local=actionTheoryChannels[eft,ctProject["Lagrangian"],shifted];
 If[FailureQ[local],Throw[local,"FM2TheoryStage"]];
 subtracted=Association@KeyValueMap[Function[{key,c},
   key->Join[c,<|"Expression"->Expand[c["Expression"]-local[key]["Expression"]]|>]],shifted];
 poles=Factor[theoryPolePart[#["Expression"],eps]]&/@Values[subtracted];
 If[!AllTrue[poles,#===0&],Throw[fail["TwoLoopSubtractionResidual","Poles remain after local subtraction."],"FM2TheoryStage"]];
 finite=transformTheoryChannels[subtracted,Function[c,Coefficient[c["Expression"],eps,0]]];
 project=projectWithResponse[eft,finite,0,matrix];If[FailureQ[project],Throw[project,"FM2TheoryStage"]];
 If[!FreeQ[project["Values"],eps|Indeterminate|_DirectedInfinity],
  Throw[fail["TwoLoopFiniteResult","Invalid finite matching coefficients."],"FM2TheoryStage"]];
 <|"Counterterms"->ctProject,"FiniteChannels"->finite,"Projection"->project,"PoleResiduals"->poles,
   "Checks"->Join[<|"LogarithmicPoleCancellation"->"passed","LocalGreenProjection"->"passed",
    "OverallCounterterm"->"inferred","IndependentOverallPoleCheck"->"not_performed",
    "ResidualAfterLocalSubtraction"->"passed","FiniteCoefficients"->"passed"|>,checks]|>
],"FM2TheoryStage"];

MatchTheoryTwoLoop[task_Association,directory_String,configuration_Association]:=
 twoLoopWithPlan[task,directory,configuration,PlanMatching[task]];
twoLoopWithPlan[task_,directory_,configuration_,plan_]:=Catch[Module[
 {out=ExpandFileName[directory],cfg=configuration,eft=task["EFT"],uv=task["UV"],eps=modelSymbol["eps"],process1,process2,stage,one,ct,ctTree,uvTwo,prepared,insertions,treeChannels,
  directions,directionData,directionRules,directionChannels,oneConfig,hard=<||>,shifted=<||>,audit,finite,correction=<||>,contributions=<||>,
  key,ch,cut,allHard,uvInsertion,eftCounterterm,uvTreePoles,terms,project,ctProject,poles},
 If[task["Request"]["Loops"]=!=2,Throw[fail["TwoLoopRequest","Request exactly two loops."],"FM2TheoryStage"]];
 If[!DirectoryQ[out],CreateDirectory[out,CreateIntermediateDirectories->True]];
 cfg=Join[cfg,<|"TadpoleFree"->(Lookup[task["Request"],"Tadpole","MSbar"]==="heavy_tadpole_free")|>];
 If[FailureQ[plan],Throw[plan,"FM2TheoryStage"]];
 (* A UV counterterm insertion is already of total order h^2: it needs the
    final Taylor order, not the extra work order of one-loop matching. *)
 process1=countertermProcesses[plan];process2=Select[plan["tasks"],#["loops"]===2&];
 directions=Table[Symbol["FeAmMatch2`HardDirection"<>StringTake[task["Identity"],12]<>"`d"<>ToString[i]],{i,Length[eft["WilsonCoefficients"]]}];
 oneConfig=Join[cfg,<|"PoleDirections"->Thread[eft["WilsonCoefficients"]->directions]|>];
 stage=timedStage["OneLoopMatching",oneLoopWithPlan[task,out<>"/one-loop",oneConfig,plan,True]];
 If[FailureQ[stage],Throw[stage,"FM2TheoryStage"]];
 {one,prepared}=stage;
 writeResultArtifact[out,"one-loop-deep",one];
 ct=one["UVRenormalization"];
 uvTwo=timedStage["UVTwoLoopAmplitudes",ComputeTheoryAmplitudes[task,2,out<>"/UV-two",Join[cfg,<|"Processes"->process2,"EpsilonOrder"->0|>]]];If[FailureQ[uvTwo],Throw[uvTwo,"FM2TheoryStage"]];writeResultArtifact[out,"uv-two-bare",uvTwo];
 writeResultArtifact[out,"uv-one-loop-counterterms",<|"Action"->ct["OneLoop"],"Vertices"->(prepared["Vertices"]/.prepared["CoefficientRules"]),
  "PotentialPolesByTopology"->ct["PotentialPolesByTopology"],"TadpoleConvention"->ct["TadpoleConvention"],
  "HeavyTadpoleCancellation"->ct["HeavyTadpoleCancellation"],"GraphRecords"->ct["DiagramAmplitudes"]["Records"]|>];
 insertions=timedStage["UVInsertionAmplitudes",ComputeTheoryAmplitudes[task,1,out<>"/UV-insertions",Join[cfg,<|"GenerationTheory"->prepared["Theory"],"Processes"->process1,"InsertionSymbol"->prepared["Marker"],"CoefficientRules"->prepared["CoefficientRules"],"EpsilonOrder"->0|>]]];
 If[FailureQ[insertions],Throw[insertions,"FM2TheoryStage"]];writeResultArtifact[out,"uv-insertions",insertions];
 ctTree=timedStage["TreeCounterterms",treeActionCounterterms[task,task["Request"]["MaxDimension"],ct]];
 If[FailureQ[ctTree],Throw[ctTree,"FM2TheoryStage"]];writeResultArtifact[out,"uv-tree-counterterms",ctTree];
 treeChannels=timedStage["TreeCountertermChannels",actionTheoryChannels[eft,ctTree["TwoLoop"],uvTwo["Channels"]]];If[FailureQ[treeChannels],Throw[treeChannels,"FM2TheoryStage"]];
 directionData=one["LocalPoleData"];
 directionRules=Thread[directions->(Last/@one["OneLoopLaurentRules"])];
 directionChannels=actionTheoryChannels[eft,directionData["DirectionAction"]/.directionRules,uvTwo["Channels"]];
 If[FailureQ[directionChannels],Throw[directionChannels,"FM2TheoryStage"]];
 Do[ch=uvTwo["Channels"][key];
  cut[x_]:=matchingWeightTruncate[x,task,Most[ch["Momenta"]],Length[ch["ExternalFields"]],0,ch["Process"]["momentum_order"]];
  allHard=cut[ch["Expression"]];
  uvInsertion=cut[insertions["Channels"][key]["Expression"]];
  (* Apply the d-dimensional one-loop matching before the final Taylor cut. *)
  eftCounterterm=cut[directionChannels[key]["Expression"]];
  uvTreePoles=cut[treeChannels[key]["Expression"]];
  If[Expand[uvTreePoles-theoryPolePart[uvTreePoles,eps]]=!=0,
   Throw[fail["UVTreeCountertermPrecision","The Eq. (159) UV tree counterterms must be pure poles in the supported scheme."],"FM2TheoryStage"]];
  terms=Expand[allHard+uvInsertion-eftCounterterm];
  AssociateTo[contributions,key->Join[KeyDrop[ch,{"Expression"}],<|"UVAllHard"->allHard,
   "UVOneLoopInsertionHard"->uvInsertion,"EFTOneLoopCountertermDirection"->eftCounterterm|>]];
  AssociateTo[hard,key->Join[ch,<|"Expression"->Expand[allHard+uvInsertion+uvTreePoles]|>]];
  AssociateTo[shifted,key->Join[ch,<|"Expression"->Expand[terms+uvTreePoles]|>]];
  AssociateTo[correction,key->Join[ch,<|"Expression"->-Coefficient[Expand[eftCounterterm],eps,0]|>]],{key,Keys[uvTwo["Channels"]]}];
 audit=auditTwoLoopChannels[eft,shifted,eps,Function[ctProj,checkPoleConsistency[task,one,ctProj,eps]],plan["Response"]];If[FailureQ[audit],Throw[audit,"FM2TheoryStage"]];
 {ctProject,finite,project,poles}=Lookup[audit,{"Counterterms","FiniteChannels","Projection","PoleResiduals"}];
 writeResultArtifact[out,"eq160-contributions",contributions];
 writeResultArtifact[out,"uv-hard-action",hard];writeResultArtifact[out,"finite-direction-correction",correction];writeResultArtifact[out,"inferred-trajectory-counterterms",ctProject];writeResultArtifact[out,"two-loop-assembled-channels",finite];
 <|"Stage"->"two_loop_green_complete","Method"->"UVHardMSbar","OneLoop"->one,"TwoLoopLaurentRules"->project["Rules"],"Projection"->project,"PoleResiduals"->poles,
  "PoleAudit"->audit["Checks"],"EFTTwoLoopCounterterms"->ctProject,"CountertermOrigin"->"Inferred from UV hard action along the matching trajectory; not an independent pole-cancellation test",
  "UVTreeCounterterms"->ctTree,"DirectionRules"->directionRules,"LocalDirectionData"->directionData,"LocalPoleEvaluation"->"ExplicitOneLoop1PI","ExternalEFTGraphGeneration"->True,
  "Scope"->"Scalar UV hard matching with explicit one-loop 1PI pole extraction; the inferred overall pole is not a universal two-loop EFT counterterm function."|>
],"FM2TheoryStage"];
