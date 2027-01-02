(* The low-level pole fixtures call diagramEFTCounterterms outside RunMatching.
   Use the configured worker pool for the duration of that call only. *)
SetAttributes[withCheckWorkers,HoldRest];
withCheckWorkers[config_Association,body_]:=Block[
 {FeAmMatch`Private`$generationWorkerCount=FeAmMatch`Private`generationWorkerCount[config],
  FeAmMatch`Private`$generationWorkers={},FeAmMatch`Private`$generationWorkersReady=0},
 Internal`WithLocalSettings[Null,body,FeAmMatch`Private`stopGenerationWorkers[]]
];
