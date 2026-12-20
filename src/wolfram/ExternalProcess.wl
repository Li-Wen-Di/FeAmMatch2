(* External process execution; physics lives in the stage modules. *)
processEnvironment[environment_List]:=Module[{inherited},
 inherited=Select[(#->Environment[#])&/@{"PATH","HOME","TMPDIR","JULIA_DEPOT_PATH","JULIA_LOAD_PATH","FEAMMATCH2_JULIA"},StringQ[Last[#]]&];
 Normal[Join[Association[inherited],Association[environment]]]
];

runExternal[command_List,directory_String,stem_String,environment_:{}]:=Module[{r},
 r=Check[RunProcess[command,All,"",ProcessDirectory->directory,ProcessEnvironment->processEnvironment[environment]],$Failed];
 If[r===$Failed,Return[fail["ExternalProcess","Could not start external program."]]];
 Export[FileNameJoin[{directory,stem<>".stdout.log"}],r["StandardOutput"],"Text"];
 Export[FileNameJoin[{directory,stem<>".stderr.log"}],r["StandardError"],"Text"];
 If[r["ExitCode"]!=0,Return[Failure["ExternalProcess",<|"MessageTemplate"->"External program returned a nonzero status.","Command"->command,"Directory"->directory,"ExitCode"->r["ExitCode"]|>]]];
 r
];

$generationWorkerCount=0;
$generationWorkers={};

startGenerationWorkers[batch_,count_]:=Module[{p,ready,command=batch["Command"],dir=batch["Directory"]},
 Do[
  p=Quiet@Check[StartProcess[command,ProcessDirectory->dir,ProcessEnvironment->processEnvironment[batch["Environment"]]],$Failed];
  If[Head[p]=!=ProcessObject,Return[fail["GenerationWorker","Could not start a Julia worker."],Module]];
  AppendTo[$generationWorkers,p],
  {Max[0,count-Length[$generationWorkers]]}];
 (* Each worker announces readiness only when it is first created. *)
 Do[
  ready=Quiet@Check[TimeConstrained[ReadLine[p],120,$Failed],$Failed];
  If[ready=!="FM2_WORKER_READY",Return[fail["GenerationWorker","A Julia worker did not initialize."],Module]],
  {p,Take[$generationWorkers,-Max[0,count-$generationWorkersReady]]}];
 $generationWorkersReady=Length[$generationWorkers];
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

runGenerationBatches[batches_List,event_String]:=Module[
 {results=batches,indices,workers,count,ready,active=<||>,next=1,start,batch,index,response,path,job,progress,info},
 indices=Flatten@Position[Lookup[batches,"Stage",{}],"generation_prepared",{1}];
 If[indices==={},Return[results]];
 If[$generationWorkerCount===0,
  Do[
   batch=batches[[index]];start=AbsoluteTime[];
   Print["FeAmGen ",batch["Task"]," vertex order ",batch["VertexOrder"]];
   job=runExternal[Join[batch["Command"],{"--once",batch["Card"],batch["Models"]}],
     batch["Directory"],"generation-launch",batch["Environment"]];
   If[FailureQ[job],Return[job,Module]];
   results[[index]]=finishOffshellTask[batch];If[FailureQ[results[[index]]],Return[results[[index]],Module]];
   recordStageTiming[event,start],
   {index,indices}];
  Return[results]];
 count=Min[$generationWorkerCount,Length[indices]];
 ready=startGenerationWorkers[batches[[First[indices]]],count];If[FailureQ[ready],Return[ready]];
 workers=Take[$generationWorkers,count];
 While[next<=Length[indices]||Length[active]>0,
  progress=False;
  Do[
   If[KeyExistsQ[active,slot],
    info=active[slot];index=info["Index"];batch=batches[[index]];path=info["Response"];
    If[FileExistsQ[path]||ProcessStatus[workers[[slot]]]=!="Running",
     response=If[FileExistsQ[path],Import[path,"Text"],"worker exited without a response"];
     If[response=!="FM2_WORKER_DONE",Return[generationFailure[batch,response],Module]];
     DeleteFile[path];
     results[[index]]=finishOffshellTask[batch];If[FailureQ[results[[index]]],Return[results[[index]],Module]];
     recordStageTiming[event,info["Started"]];KeyDropFrom[active,slot];progress=True]];
   If[!KeyExistsQ[active,slot]&&next<=Length[indices],
    index=indices[[next++]];batch=batches[[index]];
    path=FileNameJoin[{batch["Directory"],"worker-response-"<>CreateUUID[]<>".txt"}];
    Print["FeAmGen ",batch["Task"]," vertex order ",batch["VertexOrder"]];
    AssociateTo[active,slot-><|"Index"->index,"Response"->path,"Started"->AbsoluteTime[]|>];
    job=Quiet@Check[WriteLine[workers[[slot]],StringRiffle[{batch["Card"],batch["Models"],path},"\t"]],$Failed];
    If[job===$Failed,Return[generationFailure[batch,"worker rejected the request"],Module]];
    progress=True],
   {slot,count}];
  If[!progress,Pause[0.025]]];
 results
];
