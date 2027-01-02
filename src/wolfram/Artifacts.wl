(* Atomic result artifacts and content identities. *)
ClearAll[writeResultArtifact,putArtifact];
(* Keep standalone Get semantics and key order. Only the two-loop audit
   duplicates these one-loop records for convenient in-memory access. *)
putArtifact["loop-evidence",value_Association,path_]/;Lookup[value,"Stage",None]==="two_loop_green_complete"&&
 value["LocalDirectionData"]===value["OneLoop"]["LocalPoleData"]&&
 value["UVTreeCounterterms"]["UV"]===value["OneLoop"]["UVRenormalization"]:=
 With[{first=value["OneLoop"],body=ReplacePart[value,{
    Key["OneLoop"]->None,Key["LocalDirectionData"]->None,
    {Key["UVTreeCounterterms"],Key["UV"]}->None}]},
  Put[Unevaluated[With[{savedLoop=first},ReplacePart[body,{
    Key["OneLoop"]->savedLoop,Key["LocalDirectionData"]->savedLoop["LocalPoleData"],
    {Key["UVTreeCounterterms"],Key["UV"]}->savedLoop["UVRenormalization"]}]]],path]];
putArtifact[_,value_,path_]:=Put[value,path];
writeResultArtifact[directory_,name_,value_]:=Module[{path=FileNameJoin[{directory,name<>".wl"}],temporary},
 If[!DirectoryQ[directory],CreateDirectory[directory,CreateIntermediateDirectories->True]];
 temporary=path<>".tmp-"<>CreateUUID[];putArtifact[name,value,temporary];RenameFile[temporary,path,OverwriteTarget->True];
 Export[FileNameJoin[{directory,name<>".identity.json"}],<|"sha256"->IntegerString[FileHash[path,"SHA256"],16,64]|>,"RawJSON"];path];

(* Timings are observations of this execution; nested events overlap. *)
SetAttributes[timedStage,HoldRest];
timedStage[name_String,expression_]:=Module[{started=AbsoluteTime[],value},
 value=expression;
 If[FailureQ[value]&&$failedStage===None,$failedStage=name];
 recordStageTiming[name,started];
 value
];

recordStageTiming[name_,started_,finished_:Automatic]:=
 If[ListQ[$performanceEvents],AppendTo[$performanceEvents,<|"Name"->name,
   "StartedSeconds"->N[started-$performanceStarted],"ElapsedSeconds"->N[If[finished===Automatic,AbsoluteTime[],finished]-started]|>]];
