(* Work files are private to a run. Only validated results are published. *)
$failedStage=None;
$runDetails=<||>;

$resultFiles={"green/coefficients.wl","physical/basis.wl","physical/coefficient-map.wl","physical/coefficients.wl"};
$oldResultFiles={"result.wl","green/coefficients.tex","green/lagrangian.tex","green/lagrangian.wl",
 "physical/coefficients.tex","physical/lagrangian.tex","physical/lagrangian.wl","green/coefficients.identity.json",
 "green/lagrangian.identity.json","physical/coefficients.identity.json","physical/lagrangian.identity.json",
 "green/laurent-and-auxiliary.wl","green/laurent-and-auxiliary.identity.json","audit/report.json",
 "run-status.json","performance.json","toolchain-check.json","runtime-manifest.json","failure.wl"};

writeRunReport[out_,report_]:=Module[{path=FileNameJoin[{out,"run-report.json"}],temporary},
 temporary=path<>".tmp-"<>CreateUUID[];
 If[Quiet@Check[Export[temporary,report,"RawJSON"],$Failed]===$Failed,Return[fail["RunReport","Could not write the run report."]]];
 If[Quiet@Check[RenameFile[temporary,path,OverwriteTarget->True],$Failed]===$Failed,
  fail["RunReport","Could not publish the run report."],path]
];

matchingWorkspace[out_,task_,resume_]:=Module[{old,path,marker},
 If[!resume,Return[CreateDirectory[FileNameJoin[{DirectoryName[out],".fm2-work-"<>CreateUUID[]}]]]];
 old=Quiet@Check[Import[FileNameJoin[{out,"run-report.json"}],"RawJSON"],$Failed];
 path=If[AssociationQ[old],Lookup[old,"WorkDirectory",None],None];
 If[!StringQ[path]||!DirectoryQ[path]||DirectoryName[path]=!=DirectoryName[out]||
    !StringStartsQ[FileNameTake[path],".fm2-work-"],
  Return[fail["ResumeWorkspace","The output has no retained work directory."]]];
 marker=Quiet@Check[Import[FileNameJoin[{path,"work-owner.json"}],"RawJSON"],$Failed];
 If[marker=!=<|"Output"->out,"TaskIdentity"->task["Identity"]|>,
  Return[fail["ResumeWorkspace","The retained work directory and matching task do not agree."]]];
 path
];

publishMatchResults[work_,out_]:=Catch[Module[{ready,back,source,target,old={},installed={},rollback,failed},
 ready=FileNameJoin[{work,"results"}];
 If[!AllTrue[$resultFiles,FileExistsQ[FileNameJoin[{ready,#}]]&],
  Throw[fail["PublishResults","The work directory is missing a required result."],"FM2Publish"]];
 back=CreateDirectory[FileNameJoin[{work,"previous-results-"<>CreateUUID[]}]];
 rollback[]:=(Scan[DeleteFile,installed];
    Scan[RenameFile[#[[2]],#[[1]]]& ,Reverse[old]]);
 Do[
  source=FileNameJoin[{out,name}];target=FileNameJoin[{back,name}];
  If[!FileExistsQ[source]||DirectoryQ[source],Continue[]];
  If[!DirectoryQ[DirectoryName[target]],CreateDirectory[DirectoryName[target],CreateIntermediateDirectories->True]];
  failed=Quiet@Check[RenameFile[source,target],$Failed];
  If[failed===$Failed,rollback[];Throw[fail["PublishResults","An existing result could not be replaced."],"FM2Publish"]];
  AppendTo[old,{source,target}],{name,Join[$resultFiles,$oldResultFiles]}];
 Do[source=FileNameJoin[{ready,name}];target=FileNameJoin[{out,name}];
  If[!DirectoryQ[DirectoryName[target]],CreateDirectory[DirectoryName[target],CreateIntermediateDirectories->True]];
  failed=Quiet@Check[CopyFile[source,target],$Failed];
  If[failed===$Failed,rollback[];Throw[fail["PublishResults","A result could not be copied to the output directory."],"FM2Publish"]];
  AppendTo[installed,target],{name,$resultFiles}];
 True
],"FM2Publish"];

reportValue[value_?AtomQ]:=If[MemberQ[{String,Integer,Real},Head[value]]||MemberQ[{True,False,Null},value],
 value,ToString[value,InputForm]];
reportValue[value_List]:=reportValue/@value;
reportValue[value_Association]:=Association[KeyValueMap[ToString[#1]->reportValue[#2]&,value]];
reportValue[value_]:=ToString[value,InputForm];

runMatchingSession[task_,out_,config_]:=Module[{lock,result},
 If[!DirectoryQ[out],CreateDirectory[out,CreateIntermediateDirectories->True]];
 lock=FileNameJoin[{out,".fm2-lock"}];
 If[Quiet@Check[CreateDirectory[lock],$Failed]===$Failed,
  Return[fail["OutputBusy","A matching run already owns this output directory."]]];
 result=Internal`WithLocalSettings[Null,runMatchingInWorkspace[task,out,config],DeleteDirectory[lock]];
 result
];

runMatchingInWorkspace[task_,out_,config_]:=Module[
 {work,result,published,keep,retained,report,request,old,inputs,requestFile,status},
 work=matchingWorkspace[out,task,TrueQ[Lookup[config,"Resume",False]]];
 If[FailureQ[work],Return[work]];
 If[!StringQ[work]||!DirectoryQ[work],Return[fail["WorkDirectory","Could not create a matching work directory."]]];
 Export[FileNameJoin[{work,"work-owner.json"}],<|"Output"->out,"TaskIdentity"->task["Identity"]|>,"RawJSON"];
 old=Quiet@Check[Import[FileNameJoin[{out,"run-report.json"}],"RawJSON"],$Failed];
 published=If[AssociationQ[old],Lookup[old,"PublishedResultFiles",<||>],<||>];
 requestFile=Lookup[config,"RequestFile",None];
 inputs=<|"UV"->Lookup[task["UV"],"Source",Null],"GreenEFT"->Lookup[task["EFT"],"Source",Null]|>;
 If[StringQ[requestFile]&&FileExistsQ[requestFile],AssociateTo[inputs,
  "RequestFile"-><|"Path"->requestFile,"SHA256"->toolHash[requestFile]|>]];
 request=reportValue[task["Request"]];
 report=<|"Schema"->"feammatch2.run-report.v1","Status"->"running","StartTime"->DateString["ISODateTime"],
  "TaskIdentity"->task["Identity"],"Request"->request,"Inputs"->inputs,"WorkDirectory"->work,
  "PublishedResultFiles"->published|>;
 status=writeRunReport[out,report];If[FailureQ[status],Return[status]];
 result=If[IntegerQ[$generationWorkerCount]&&$generationWorkerCount>=0&&
    IntegerQ[Lookup[config,"FORMWorkers",1]]&&Lookup[config,"FORMWorkers",1]>=1,
   Internal`WithLocalSettings[Null,runTheoryMatching[task,work,config],stopGenerationWorkers[]],
   fail["WorkerCount","JuliaWorkers must be nonnegative and FORMWorkers must be positive."]];
 If[AssociationQ[result]&&Lookup[result,"Stage",None]==="complete",
  status=timedStage["PublishResults",publishMatchResults[work,out]];
  If[FailureQ[status],result=status,
   published=Association[(#->toolHash[FileNameJoin[{out,#}]])& /@ $resultFiles];
   AssociateTo[result,"Directory"->out];publishIntermediates[]],
  If[!FailureQ[result],result=fail["MatchingRun","The matching run returned an invalid result."]]];
 keep=TrueQ[Lookup[config,"KeepWork",False]];
 AssociateTo[report,"IntegrationsStartedWithGenerationPending"->$overlappedIntegrations];
 AssociateTo[report,"IntermediateCache"->Join[<|"Enabled"->StringQ[$cacheRoot],
   "JuliaWorkers"->$generationWorkerCount,"FORMWorkers"->Lookup[config,"FORMWorkers",1]|>,$cacheStats]];
 retained=keep||FailureQ[result];
 AssociateTo[report,{"Status"->If[FailureQ[result],"failed","complete"],"EndTime"->DateString["ISODateTime"],
  "ElapsedSeconds"->N[AbsoluteTime[]-$performanceStarted],"FORM"->$formExecutionStats,
  "Events"->$performanceEvents,"PublishedResultFiles"->published,"WorkDirectory"->If[retained,work,Null]}];
 If[FailureQ[result],AssociateTo[report,{"FailureStage"->If[$failedStage===None,First[result],$failedStage],
  "Error"->reportValue[result],"DiagnosticLogs"->(StringDrop[#,StringLength[work]+1]& /@
    FileNames["*.log",work,Infinity]),"GenerationCheckpoints"->(StringDrop[#,StringLength[work]+1]& /@
    FileNames["generation.json",work,Infinity])}]];
 report=Join[report,$runDetails];
 status=writeRunReport[out,report];If[FailureQ[status],Return[status]];
 If[!retained,DeleteDirectory[work,DeleteContents->True]];
 result
];
