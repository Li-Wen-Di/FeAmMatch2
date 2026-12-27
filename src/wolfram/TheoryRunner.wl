(* Independent-action entry point. Only fully audited stages report complete. *)
ClearAll[runTheoryMatching,buildCleanExportRules,applySymbolMap];
applySymbolMap[a_Association,rules_List]:=Association[KeyValueMap[applySymbolMap[#1,rules]->applySymbolMap[#2,rules]&,a]];
applySymbolMap[list_List,rules_List]:=applySymbolMap[#,rules]&/@list;
applySymbolMap[expr_,rules_List]:=expr/.rules;
buildCleanExportRules[exprs_List,task_Association,basis_Association]:=Catch[Module[
 {lightPairs=task["LightFieldMap"],allSyms,targets=<||>,rules={},s,ctx,name,target,allowedMerge,unpacked},
 (* Matched light fields from UV and EFT intentionally merge to the same exported symbol. *)
 allowedMerge=Association[Flatten[Table[{First[p]->SymbolName[Last[p]],Last[p]->SymbolName[Last[p]]},{p,lightPairs}]]];
 unpacked=exprs//.a_Association:>Normal[a];
 allSyms=DeleteDuplicates[Cases[unpacked,sym_Symbol/;!MemberQ[{"System`","Global`"},Context[Evaluate[sym]]],{0,Infinity},Heads->True]];
 Do[
  ctx=Context[Evaluate[s]];name=SymbolName[s];
  Which[
   s===ScalarJet||s===SP||s===Clausen2,Continue[],
   StringStartsQ[ctx,"FeAmMatch2`Input"]||StringStartsQ[ctx,"FeAmMatch2`Physical"]||
   StringStartsQ[ctx,"FeAmMatch2`Conversion"]||StringStartsQ[ctx,"FeAmMatch2`HigherGreen"]||
   StringStartsQ[ctx,"FeAmMatch2`HigherPhysical"]||StringStartsQ[ctx,"FeAmMatch2`Lorentz"]||
   StringStartsQ[ctx,"FeAmMatch2`Model`"]||StringStartsQ[name,"physicalLorentz"],
    target=Symbol["Global`"<>Lookup[allowedMerge,s,name]];
    If[KeyExistsQ[targets,target]&&targets[target]=!=s&&!(KeyExistsQ[allowedMerge,s]&&KeyExistsQ[allowedMerge,targets[target]]&&allowedMerge[s]===allowedMerge[targets[target]]),
     Throw[fail["ExportSymbolCollision","Stripping internal symbol contexts caused a symbol collision on "<>ToString[target]],"FM2TheoryStage"]];
    targets[target]=s;
    AppendTo[rules,s->target],
   True,Continue[]],
  {s,allSyms}];
 rules
],"FM2TheoryStage"];
truncateTheoryCoefficientRules[theory_,rules_,task_,physical_:False]:=Catch[Module[{terms,dimensions,value,output={},light},
 light=Lookup[Select[task["UV"]["Fields"],#["Role"]==="light"&],"Mass",{}];
 Do[terms=ExtractScalarTerms[Join[theory,<|"Lagrangian"->D[theory["Lagrangian"],First[rule]]|>]];
  If[FailureQ[terms],Throw[terms,"FM2TheoryStage"]];dimensions=DeleteDuplicates[Lookup[Select[terms,#["Coefficient"]=!=0&],"OperatorDimension"]];
  If[Length[dimensions]=!=1,Throw[fail["CoefficientWeight","A coefficient must multiply operators with a unique local dimension."],"FM2TheoryStage"]];
  value=If[physical,physicalWeightCut[Last[rule],task["Request"],light,First[dimensions]],
    matchingWeightTruncate[Last[rule],task,{},First[dimensions]]];
  AppendTo[output,First[rule]->Factor[value]],{rule,rules}];output
],"FM2TheoryStage"];
runTheoryMatching[task_,directory_,configuration_]:=Catch[Module[
 {out=ExpandFileName[directory],config,request=task["Request"],eft=task["EFT"],plan,basis,higherPhysical,higherGreen,conversionDim,conversionRequest,conversion,green,physical,h,loops,rules,conversionRules,extendedConversionRules,targetPhysicalRules,physicalRules,one,two,finite,status,preflight,sourceSnapshot,externalSnapshot,map,roundTrip,oneLoopResiduals=<||>},
 If[Complement[Keys[request],{"Loops","MaxDimension","PhysicalBasis","Scheme","Tadpole","Vacuum","ParameterWeights","LightFieldMap","PhysicalFieldMap","LoopSymbol","BasisConversionCounting"}]=!={},Throw[fail["RequestKeys","Recreate this task with the current CreateMatchingTask API."],"FM2TheoryStage"]];
 If[!DirectoryQ[out],CreateDirectory[out,CreateIntermediateDirectories->True]];
 status=<|"Schema"->"feammatch2.run-status.v2","Status"->"running","TaskIdentity"->task["Identity"],"Loops"->request["Loops"],"MatchingMethod"->"UVHardMSbar","LocalPoleBackend"->"FeAmGen1PIFORM"|>;
 AssociateTo[$runDetails,"Matching"->status];
 If[!loadedSourceCurrentQ[],Throw[fail["ReloadPackage","Package sources changed after loading. Reload FeAmMatch2.wl before starting a new calculation."],"FM2TheoryStage"]];sourceSnapshot=packageSourceSnapshot[];$formAdapterHash=formAdapterHash[];
 preflight=timedStage["CheckToolchain",CheckToolchain[KeyDrop[configuration,"ToolchainCheck"],
  "Mode"->"full","Probe"->(KeyExistsQ[configuration,"ToolchainCheck"]||TrueQ[Lookup[configuration,"ProbeTools",True]]),
  "RequireABC4EFT"->(request["PhysicalBasis"]===Automatic),"PreviousCheck"->Lookup[configuration,"ToolchainCheck",None]]];
 If[FailureQ[preflight],
  AssociateTo[$runDetails,"Toolchain"->Lookup[preflight[[2]],"Report",<||>]];Throw[preflight,"FM2TheoryStage"]];
 config=preflight["config"];AssociateTo[$runDetails,"Toolchain"->preflight];
 externalSnapshot=externalSourceSnapshot[config];config=Join[config,<|"ExternalSourceIdentity"->theoryIdentity[externalSnapshot]|>];
 AssociateTo[$runDetails,"Provenance"-><|"WolframVersion"->$Version,"PackageRoot"->toolRoot[],
  "ProductionSources"->sourceSnapshot,"ExternalSources"->externalSnapshot,"TaskIdentity"->task["Identity"]|>];
 plan=timedStage["PlanMatching",PlanMatching[task]];If[FailureQ[plan],Throw[plan,"FM2TheoryStage"]];
 loops=request["Loops"];h=Lookup[request,"LoopSymbol",modelSymbol["h"]];
 conversionDim=request["MaxDimension"]+If[Lookup[request,"BasisConversionCounting","FixedUVLightMass"]==="EFTSoftMass",0,2 loops];
 basis=timedStage["ResolvePhysicalBasis",ResolvePhysicalBasis[eft,request,FileNameJoin[{out,"basis"}],config]];If[FailureQ[basis],Throw[basis,"FM2TheoryStage"]];
 higherPhysical=timedStage["ResolveHigherDimPhysicalBasis",ResolveHigherDimPhysicalBasis[eft,basis,request,conversionDim,FileNameJoin[{out,"basis"}],config]];If[FailureQ[higherPhysical],Throw[higherPhysical,"FM2TheoryStage"]];
 green=timedStage["TreeMatching",diagramTreeMatching[task,out<>"/tree",config]];If[FailureQ[green],Throw[green,"FM2TheoryStage"]];
 config=Join[config,<|"DiagramTree"->green|>];
 rules=green["Rules"];
 If[loops===2,
  two=MatchTheoryTwoLoop[task,FileNameJoin[{out,"loops","two"}],config];If[FailureQ[two],Throw[two,"FM2TheoryStage"]];one=two["OneLoop"];
  oneLoopResiduals=Lookup[one,"HigherDimOneLoopResiduals",<||>];
  If[TrueQ[Lookup[config,"KeepWork",False]],writeResultArtifact[out,"loop-evidence",two]];
  rules=Thread[eft["WilsonCoefficients"]->((Last/@rules)+h(Coefficient[#,modelSymbol["eps"],0]&/@(Last/@one["OneLoopLaurentRules"]))+h^2(Coefficient[#,modelSymbol["eps"],0]&/@(Last/@two["TwoLoopLaurentRules"])) )]];
 If[loops===1,
  one=MatchTheoryOneLoop[task,FileNameJoin[{out,"loops","one"}],config];If[FailureQ[one],Throw[one,"FM2TheoryStage"]];
  oneLoopResiduals=Lookup[one,"HigherDimOneLoopResiduals",<||>];
  If[TrueQ[Lookup[config,"KeepWork",False]],writeResultArtifact[out,"loop-evidence",one]];
  finite=Last/@one["OneLoopLaurentRules"];finite=Coefficient[#,modelSymbol["eps"],0]&/@finite;
  rules=Thread[eft["WilsonCoefficients"]->((Last/@rules)+h finite)]];
 conversionRules=rules;rules=truncateTheoryCoefficientRules[eft,rules,task];If[FailureQ[rules],Throw[rules,"FM2TheoryStage"]];
 higherGreen=timedStage["BuildHigherDimGreenExtension",buildHigherDimGreenExtension[task,green["Rules"],oneLoopResiduals,conversionDim]];If[FailureQ[higherGreen],Throw[higherGreen,"FM2TheoryStage"]];
 conversionRequest=Join[request,<|"ConversionMaxDimension"->conversionDim,"MaxFieldDegree"->request["MaxDimension"]|>];
 conversion=timedStage["DeriveBasisConversion",DeriveBasisConversion[higherGreen["ExtendedEFT"],higherPhysical["ExtendedPhysical"],conversionRequest]];If[FailureQ[conversion],Throw[conversion,"FM2TheoryStage"]];
 extendedConversionRules=Join[conversionRules,higherGreen["HigherRules"]];
 physical=timedStage["ApplyBasisConversion",ApplyBasisConversion[conversion,extendedConversionRules,basis["WilsonCoefficients"]]];If[FailureQ[physical],Throw[physical,"FM2TheoryStage"]];
 targetPhysicalRules=Select[physical["Rules"],MemberQ[basis["WilsonCoefficients"],First[#]]&];
 physicalRules=truncateTheoryCoefficientRules[basis,targetPhysicalRules,task,True];
 If[FailureQ[physicalRules],Throw[physicalRules,"FM2TheoryStage"]];
 physical=Join[physical,<|"ConversionMaxDimension"->conversionDim,"HigherDimPhysicalRules"->Select[physical["Rules"],!MemberQ[basis["WilsonCoefficients"],First[#]]&]|>];
 map=physicalCoefficientMap[physical,basis,rules,conversionRules,task,higherGreen,higherPhysical];
 roundTrip=timedStage["VerifyCoefficientMap",ReconstructPhysicalCoefficients[map,rules]];
 If[FailureQ[roundTrip]||First/@physicalRules=!=First/@roundTrip||
    !AllTrue[MapThread[Subtract,{Last/@physicalRules,Last/@roundTrip}],TrueQ[Together[Expand[#]]===0]&],
   Throw[fail["CoefficientMap","The exported coefficient map does not reproduce the physical coefficients."],"FM2TheoryStage"]];
 physical=Join[physical,<|"UntruncatedRules"->targetPhysicalRules,"Rules"->physicalRules,
  "Lagrangian"->(basis["Lagrangian"]/.physicalRules),"PowerCounting"->request["ParameterWeights"]|>];
 Do[If[!DirectoryQ[path],CreateDirectory[path,CreateIntermediateDirectories->True]],
  {path,FileNameJoin[{out,"results",#}]& /@ {"green","physical"}}];
 With[{basisExport=KeyTake[basis,{"Fields","Parameters","Lagrangian","WilsonCoefficients","Identity"}]},
  Module[{cleanRules,pubGreen,pubPhysical,pubBasis,pubMap,pubRoundTrip},
   cleanRules=buildCleanExportRules[{rules,physicalRules,basisExport,map},task,basis];
   If[FailureQ[cleanRules],Throw[cleanRules,"FM2TheoryStage"]];
   pubGreen=applySymbolMap[rules,cleanRules];
   pubPhysical=applySymbolMap[physicalRules,cleanRules];
   pubBasis=applySymbolMap[basisExport,cleanRules];
   pubMap=applySymbolMap[map,cleanRules];
   pubRoundTrip=ReconstructPhysicalCoefficients[pubMap,pubGreen];
   If[FailureQ[pubRoundTrip]||First/@pubPhysical=!=First/@pubRoundTrip||
      !AllTrue[MapThread[Subtract,{Last/@pubPhysical,Last/@pubRoundTrip}],TrueQ[Together[Expand[#]]===0]&],
     Throw[fail["ExportRoundTrip","Published clean-symbol coefficient map failed round-trip verification."],"FM2TheoryStage"]];
   Block[{$Context="Global`",$ContextPath={"Global`","FeAmMatch2`","System`"}},
    Put[pubGreen,FileNameJoin[{out,"results","green","coefficients.wl"}]];
    Put[pubPhysical,FileNameJoin[{out,"results","physical","coefficients.wl"}]];
    Put[pubBasis,FileNameJoin[{out,"results","physical","basis.wl"}]];
    Put[pubMap,FileNameJoin[{out,"results","physical","coefficient-map.wl"}]]]]];
 If[sourceSnapshot=!=packageSourceSnapshot[],Throw[fail["SourcesChangedDuringRun","Production sources changed during this run. Checkpoints were retained, but the mixed-source run is not published as complete."],"FM2TheoryStage"]];
 If[externalSnapshot=!=externalSourceSnapshot[config],Throw[fail["ExternalSourcesChanged","An external tool or physics source changed during the run. Checkpoints were retained."],"FM2TheoryStage"]];
 status=Join[status,<|"Status"->"complete","GreenAudit"->"passed","PhysicalAudit"->"passed","PhysicalBasisIdentity"->basis["Identity"],"ConversionMaxDimension"->conversionDim,"SourceIdentity"->theoryIdentity[sourceSnapshot],"ExternalSourceIdentity"->theoryIdentity[externalSnapshot],
  "Coverage"-><|"GreenRank"->plan["Response"]["Rank"],"CoefficientCount"->Length[eft["WilsonCoefficients"]],"GeneratedChannelCount"->Length[plan["Response"]["Channels"]],"AllGeneratedMomentumRowsChecked"->True,"FullGreenBasisCompletenessProven"->False|>,
  "ExternalEFTGraphGeneration"->(loops>0),
  "OverallTwoLoopPoleAudit"->"Inferred matching-trajectory counterterms; pole removal itself is not independent validation",
  "BasisConversionCounting"->map["BasisConversionCounting"],
  "Scope"->"Real scalar components, canonical diagonal UV free action, nonderivative renormalizable UV potential, dimensions through six and one heavy threshold. Passing generated channels is not a full Green-basis completeness proof."|>];
 status=Join[status,<|"CoefficientMap"->"passed",
  "OneLoopPoleCheck"->If[loops>0,If[AllTrue[one["PoleResiduals"],TrueQ[#===0]&],"passed","failed"],"not_applicable"],
  "TwoLoopPoleCheck"->If[loops===2,If[AllTrue[two["PoleResiduals"],TrueQ[#===0]&],"passed","failed"],"not_applicable"]|>];
 AssociateTo[$runDetails,"Matching"->status];
 <|"Stage"->"complete","Directory"->out,"Loops"->loops,"GreenRules"->rules,"GreenLagrangian"->(eft["Lagrangian"]/.rules),"Physical"->physical,"Audit"->status|>
],"FM2TheoryStage"];
RunMatching[task_Association/;Lookup[task,"Schema",""]==="feammatch2.matching-task.v2",directory_String,configuration_Association]:=Block[
 {$generationWorkers={},$generationWorkersReady=0,$generationWorkerCount=Lookup[configuration,"JuliaWorkers",
  If[Environment["FM2_PERSISTENT_JULIA"]==="1"||TrueQ[Lookup[configuration,"PersistentJuliaWorker",True]],1,0]],
  $formAdapterHash=None,$formTaskCache=<||>,$formAssetDigestCache=<||>,$sessionUFOCache=<||>,$formExecutionStats=<|"Executed"->0,"Hits"->0,"ExecutionSeconds"->0.|>,
  $performanceEvents={},$performanceStarted=AbsoluteTime[],$runDetails=<||>,$failedStage=None},
 runMatchingSession[task,ExpandFileName[directory],configuration]
];

RunMatching[___]:=fail["MatchingTask","Use RunMatching[CreateMatchingTask[uv,eft,request],directory,config]."];
