(* External process execution; physics lives in the stage modules. *)
(* Child kernels read installed paclets without starting updates during short batch jobs. *)
kernelScript[executable_,script_]:={executable,"-pacletreadonly","-script",script};

processEnvironment[environment_List]:=Module[{inherited},
 inherited=Select[(#->Environment[#])&/@{"PATH","HOME","TMPDIR","JULIA_DEPOT_PATH","JULIA_LOAD_PATH","FEAMMATCH2_JULIA"},StringQ[Last[#]]&];
 Normal[Join[Association[inherited],Association[environment]]]
];

runExternal[command_List,directory_String,stem_String,environment_:{}]:=Module[{r},
 r=Check[RunProcess[command,All,ProcessDirectory->directory,ProcessEnvironment->processEnvironment[environment]],$Failed];
 If[r===$Failed,Return[fail["ExternalProcess","Could not start external program."]]];
 Export[FileNameJoin[{directory,stem<>".stdout.log"}],r["StandardOutput"],"Text"];
 Export[FileNameJoin[{directory,stem<>".stderr.log"}],r["StandardError"],"Text"];
 If[r["ExitCode"]!=0,Return[Failure["ExternalProcess",<|"MessageTemplate"->"External program returned a nonzero status.","Command"->command,"Directory"->directory,"ExitCode"->r["ExitCode"]|>]]];
 r
];

$generationWorkerCount=0;
$generationWorkers={};

launchGenerationWorkers[batch_,count_]:=Module[{p,command=batch["Command"],dir=batch["Directory"]},
 Do[
  p=Quiet@Check[StartProcess[command,ProcessDirectory->dir,ProcessEnvironment->processEnvironment[batch["Environment"]]],$Failed];
  If[Head[p]=!=ProcessObject,Return[fail["GenerationWorker","Could not start a Julia worker."],Module]];
  AppendTo[$generationWorkers,p],
  {Max[0,count-Length[$generationWorkers]]}];
 True
];

startGenerationWorkers[batch_,count_]:=Module[{p,ready},
 If[count<=$generationWorkersReady,Return[True]];
 ready=launchGenerationWorkers[batch,count];If[FailureQ[ready],Return[ready]];
 (* Early launch can start more workers than the first batch will use. *)
 Do[
  ready=Quiet@Check[TimeConstrained[ReadLine[p],120,$Failed],$Failed];
  If[ready=!="FM2_WORKER_READY",Return[fail["GenerationWorker","A Julia worker did not initialize."],Module]],
  {p,Take[$generationWorkers,{$generationWorkersReady+1,count}]}];
 $generationWorkersReady=count;
 True
];

$generationWorkersReady=0;
stopGenerationWorkers[]:=(Do[
 If[ProcessStatus[p]==="Running",Quiet[Check[WriteLine[p,"quit"],Null]]],{p,$generationWorkers}];
 Do[If[ProcessStatus[p]==="Running",Quiet[Check[TimeConstrained[While[ProcessStatus[p]==="Running",Pause[0.025]],3,KillProcess[p]],Null]]],{p,$generationWorkers}];
 $generationWorkers={};$generationWorkersReady=0;);

generationFailure[batch_,response_]:=Failure["GenerationWorker",<|
 "MessageTemplate"->"The Julia worker failed. Check the batch logs.",
 "Directory"->batch["Directory"],"Response"->response|>];

(* Julia workers claim jobs independently of the Wolfram integration loop.
   The original batch index is used for both cached and fresh results. *)
runGenerationBatches[batches_List,event_String,consume_:None]:=Module[
 {results=batches,indices,workers,count,ready,start,batch,index,job,queue,deliver,dir,ok=False,run},
 indices=Flatten@Position[Lookup[batches,"Stage",{}],"generation_prepared",{1}];
 deliver[i_]:=If[consume===None,results[[i]],results[[i]]=consume[results[[i]],i]];
 If[indices==={}||$generationWorkerCount===0,
  Do[
   If[batches[[index]]["Stage"]==="generation_prepared",
    batch=batches[[index]];start=AbsoluteTime[];
    Print["FeAmGen ",batch["Task"]," vertex order ",batch["VertexOrder"]];
    job=runExternal[Join[batch["Command"],{"--once",batch["Card"],batch["Models"]}],
      batch["Directory"],"generation-launch",batch["Environment"]];
    If[FailureQ[job],Return[job,Module]];
    results[[index]]=finishOffshellTask[batch];If[FailureQ[results[[index]]],Return[results[[index]],Module]];
    recordStageTiming[event,start]];
   If[FailureQ[deliver[index]],Return[results[[index]],Module]],
   {index,Length[batches]}];
  Return[results]];
 queue=Complement[Range[Length[batches]],indices];
 count=Min[$generationWorkerCount,Length[indices]];
 batch=batches[[First[indices]]];
 If[count>$generationWorkersReady,
  ready=timedStage["JuliaWorkerReadyWait",startGenerationWorkers[batch,count]];
  If[FailureQ[ready],Return[ready]]];
 workers=Take[$generationWorkers,count];
 dir=CreateDirectory[FileNameJoin[{batch["Directory"],"queue-"<>CreateUUID[]}]];
 If[!StringQ[dir],Return[generationFailure[batch,"cannot create shared queue"]]];
 run[]:=Module[{paths,manifest,remaining=indices,completed,path,response,errors,done,workerDone,position},
  paths=Lookup[batches[[indices]],{"Card","Models"}];
  If[AnyTrue[Flatten[paths],StringContainsQ[#,{"\t","\r","\n"}]&],
   Return[generationFailure[batch,"invalid control character in generation path"]]];
  manifest=StringRiffle[MapThread[StringRiffle[Prepend[#2,ToString[#1]],"\t"]&,{indices,paths}],"\n"];
  If[Export[FileNameJoin[{dir,"tasks.tsv"}],manifest,"Text",CharacterEncoding->"UTF8"]===$Failed,
   Return[generationFailure[batch,"cannot publish generation manifest"]]];
  Do[
   job=Quiet@Check[WriteLine[workers[[slot]],StringRiffle[{"FM2_QUEUE",dir,ToString[slot]},"\t"]],$Failed];
   If[job===$Failed,Return[generationFailure[batch,"worker rejected the queue"],Module]],
   {slot,count}];
  done=Table[FileNameJoin[{dir,"done-"<>ToString[slot]}],{slot,count}];
  errors=Table[FileNameJoin[{dir,"error-"<>ToString[slot]}],{slot,count}];
  path[i_]:=FileNameJoin[{dir,"result-"<>ToString[i]}];
  workerDone=False;
  While[remaining=!={}||queue=!={}||!workerDone,
   If[!workerDone,
    position=SelectFirst[errors,FileExistsQ,None];
    If[position=!=None,
     response=Import[position,"RawJSON"];
     index=SelectFirst[indices,ToString[#]===Lookup[response,"index",None]&,First[indices]];
     Return[generationFailure[batches[[index]],response],Module]];
    If[AnyTrue[workers,ProcessStatus[#]=!="Running"&],
     Return[generationFailure[batch,"worker exited while processing the queue"],Module]];
    workerDone=AllTrue[done,FileExistsQ]];
   completed=Select[remaining,FileExistsQ[path[#]]&];
   remaining=Complement[remaining,completed];
   If[workerDone&&remaining=!={},Return[generationFailure[batches[[First[remaining]]],"missing result"],Module]];
   Do[
    response=Import[path[i],"RawJSON"];
    If[!AssociationQ[response]||!AllTrue[Lookup[response,{"start","end"}],NumberQ]||
       !MemberQ[ToString/@Range[count],response["slot"]]||response["end"]<response["start"],
     Return[generationFailure[batches[[i]],"invalid worker timing record"],Module]];
    recordStageTiming[event,AbsoluteTime[FromUnixTime[response["start"]]],AbsoluteTime[FromUnixTime[response["end"]]]];
    results[[i]]=finishOffshellTask[batches[[i]]];
    If[FailureQ[results[[i]]],Return[results[[i]],Module]];
    AppendTo[queue,i],{i,completed}];
   If[queue=!={},
    index=First[queue];queue=Rest[queue];
    If[consume=!=None&&AnyTrue[remaining,!FileExistsQ[path[#]]&],$overlappedIntegrations++];
    If[FailureQ[deliver[index]],Return[results[[index]],Module]],
    If[!workerDone,Pause[0.025]]]];
  ok=True;results
 ];
 Internal`WithLocalSettings[Null,run[],
  If[ok,DeleteDirectory[dir,DeleteContents->True],
   Quiet[CreateFile[FileNameJoin[{dir,"cancel"}]]];stopGenerationWorkers[]]]
];
