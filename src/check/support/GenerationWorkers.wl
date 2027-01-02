(* The low-level pole fixtures call diagramEFTCounterterms outside RunMatching.
   Use the configured worker pool for the duration of that call only. *)
SetAttributes[withCheckWorkers,HoldRest];
withCheckWorkers[config_Association,body_]:=Block[
 {FeAmMatch2`Private`$generationWorkerCount=FeAmMatch2`Private`generationWorkerCount[config],
  FeAmMatch2`Private`$generationWorkers={},FeAmMatch2`Private`$generationWorkersReady=0},
 Internal`WithLocalSettings[Null,body,FeAmMatch2`Private`stopGenerationWorkers[]]
];
