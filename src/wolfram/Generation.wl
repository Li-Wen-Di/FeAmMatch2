(* FeAmGen/QGRAF worker for the sole independent-action workflow. *)
ClearAll[prepareOffshellTask,finishOffshellTask];
prepareOffshellTask[theory_Association,inputCard_Association,output_String,task_Association,vertexOrder_Integer,config_Association]:=Module[
 {root=ExpandFileName[output],dir,card,launcher,qgraf,python,helper,scripts,shim,shimText,environment,job,
  identity,marker,previous,outputs,dependencies,prior,archive,policy},
 dir=FileNameJoin[{root,"generated",task["id"]<>"_V"<>ToString[vertexOrder]}];
 If[!DirectoryQ[dir],CreateDirectory[dir,CreateIntermediateDirectories->True]];
 {launcher,qgraf,python}=Lookup[config,{"JuliaExecutable","QGRAFExecutable","PythonExecutable"},Missing[]];
 If[!AllTrue[{launcher,qgraf,python},StringQ[#]&&FileExistsQ[#]&],Return[fail["GeneratorToolchain","Declare JuliaExecutable, QGRAFExecutable and PythonExecutable."]]];
 helper=FileNameJoin[{toolRoot[],"src","python","entry.py"}];scripts=FileNameJoin[{toolRoot[],"src","julia"}];
 card=inputCard;
 AssociateTo[card,"fm2_zero_momentum_compression"->Lookup[config,"ZeroMomentumCompression",card["fm2_zero_momentum_compression"]]];
 policy=<|"schema"->"feammatch2.graph-policy.v1","matching_object"->Lookup[task,"matching_object","1LPI"],"light_fields"->card["fm2_light_fields"],
  "auxiliary_external_fields"->Lookup[card,"fm2_auxiliary_external_fields",{}],
  "external_only_fields"->Lookup[card,"fm2_external_only_fields",{}],
  "tadpole_free"->card["fm2_tadpole_free"],"zero_boundary_vertices"->card["fm2_zero_boundary_vertices"],"max_zero_vertices"->card["fm2_max_zero_vertices"],
  "compress_zero_momentum"->TrueQ[card["fm2_zero_momentum_compression"]],"zero_external_momenta"->(task["momentum_order"]===0&&TrueQ[Lookup[config,"ZeroExternalForPotentialTasks",True]]),"derivative_order"->task["momentum_order"]|>;
 If[TrueQ[policy["compress_zero_momentum"]]&&(!TrueQ[policy["zero_external_momenta"]]||task["momentum_order"]>0),Return[fail["GraphCompressionPolicy","Compression is allowed only for zero-external-momentum potential tasks."]]];
 AssociateTo[card,{"fm2_graph_policy"->policy,
  "fm2_qgraf_preselection"->TrueQ[Lookup[config,"QGRAFPreselection",True]]}];
 If[task["momentum_order"]===0&&TrueQ[Lookup[config,"ZeroExternalForPotentialTasks",True]],
  AssociateTo[card,"momentum_symmetry"->Table[{"K"<>ToString[i],"0"},{i,task["legs"]}]]];
 dependencies=Join[{FileNameJoin[{DirectoryName[$packageFile],"Generation.wl"}],helper,launcher,qgraf},
  FileNames["*.jl",scripts],helperSourceFiles[],{python}];
 dependencies=Join[dependencies,Select[FileNameJoin[{FileNameJoin[{toolRoot[],"packages"}],#}]&/@{"Project.toml","Manifest.toml"},FileExistsQ],FileNames["*.py",FileNameJoin[{root,"models",card["model_name"]}]]];
 identity=IntegerString[Hash[{theory["Identity"],card,Lookup[config,"PythonIdentity",<||>],Lookup[config,"ExternalSourceIdentity",None],FileHash[#,"SHA256"]&/@dependencies},"SHA256"],16,64];
 marker=FileNameJoin[{dir,"generation.json"}];outputs={"amplitudes.json","graphs-selected.json","graph-decisions.jsonl","zero-momentum-groups.json","graph-selection.request.json","graph-selection.response.json","qgraf.request.json","qgraf.response.json","model.qgraf.used"};
 If[TrueQ[card["fm2_qgraf_preselection"]],AppendTo[outputs,"qgraf.used.dat"]];
 If[FileExistsQ[marker],previous=Import[marker,"RawJSON"];
  If[Lookup[previous,"input_sha256",""]===identity&&And@@Table[FileExistsQ[FileNameJoin[{dir,f}]]&&Lookup[Lookup[previous,"output_sha256",<||>],f,""]===IntegerString[FileHash[FileNameJoin[{dir,f}],"SHA256"],16,64],{f,outputs}],
   Return[<|"Stage"->"amplitudes_generated","Directory"->dir,"Graphs"->previous["graphs"],"Task"->task["id"],"VertexOrder"->vertexOrder,"Cache"->"content_verified_hit"|>]]];
 If[FileExistsQ[marker],DeleteFile[marker]];
 prior=Select[FileNames["*",dir],DirectoryQ[#]&&(StringEndsQ[#,"_amplitudes"]||StringEndsQ[#,"_visuals"])&];
 If[prior=!={},archive=FileNameJoin[{dir,"previous-generations",CreateUUID[]}];CreateDirectory[archive,CreateIntermediateDirectories->True];
  Do[RenameDirectory[path,FileNameJoin[{archive,FileNameTake[path]}]],{path,prior}]];
 AssociateTo[card,"fm2_helper_task_id"->(task["id"]<>"-V"<>ToString[vertexOrder]<>"-"<>CreateUUID[])];
 (* YAML.jl rejects literal tab indentation even for JSON flow documents. *)
 Export[FileNameJoin[{dir,"process.json"}],StringReplace[ExportString[card,"RawJSON"],"\t"->"  "],"Text"];
 shim=FileNameJoin[{dir,"qgraf"}];
 shimText="#!"<>python<>"\nimport sys,json,hashlib\nfrom pathlib import Path\nsys.path.insert(0,"<>ExportString[DirectoryName[helper],"RawJSON"]<>")\nimport entry\np=Path('model.qgraf')\nr={'schema':'feammatch2.helper-request.v1','task_id':"<>ExportString[card["fm2_helper_task_id"]<>"-qgraf","RawJSON"]<>",'action':'qgraf-run','directory':str(Path.cwd()),'executable':"<>ExportString[qgraf,"RawJSON"]<>",'response_file':str(Path('qgraf.response.json').resolve()),'inputs':[{'path':str(f.resolve()),'sha256':entry.sha(f)} for f in (p,Path('qgraf.dat'),Path('process.json'))]}\nPath('qgraf.request.json').write_text(json.dumps(r))\nsys.argv=['entry','--request','qgraf.request.json']\nraise SystemExit(entry.main())\n";
 Export[shim,StringReplace[shimText,"\\/"->"/"],"Text"];job=runExternal[{"/bin/chmod","+x",shim},dir,"qgraf-shim"];If[FailureQ[job],Return[job]];
 environment={"FORM"->config["FORMExecutable"],"TFORM"->Lookup[config,"TFORMExecutable",""],"QGRAF"->shim,"FEAMMATCH2_REAL_QGRAF"->qgraf,"FEAMMATCH2_PYTHON"->python,"FEAMMATCH2_GRAPH_HELPER"->helper};
 <|"Stage"->"generation_prepared","Directory"->dir,"Task"->task["id"],"VertexOrder"->vertexOrder,
   "Command"->juliaCommand[config,{FileNameJoin[{scripts,"worker.jl"}]}],
   "Card"->FileNameJoin[{dir,"process.json"}],"Models"->FileNameJoin[{root,"models"}],
   "Environment"->environment,"Marker"->marker,"Identity"->identity,"Outputs"->outputs|>
];

finishOffshellTask[batch_Association]:=Module[
 {dir=batch["Directory"],response,selected,hashes,marker=batch["Marker"],temporary},
 Do[response=validateHelperResponse[FileNameJoin[{dir,stem<>".request.json"}],FileNameJoin[{dir,stem<>".response.json"}]];
  If[FailureQ[response],Return[response,Module]],{stem,{"qgraf","graph-selection"}}];
 selected=Import[FileNameJoin[{dir,"graphs-selected.json"}],"RawJSON"];
 If[!ListQ[selected]||!AllTrue[batch["Outputs"],FileExistsQ[FileNameJoin[{dir,#}]]&],
  Return[fail["GenerationOutputs","A completed Julia batch is missing required artifacts."]]];
 hashes=Association[Map[#->toolHash[FileNameJoin[{dir,#}]]&,batch["Outputs"]]];
 temporary=marker<>".tmp-"<>CreateUUID[];
 Export[temporary,<|"input_sha256"->batch["Identity"],"graphs"->Length[selected],"output_sha256"->hashes|>,"RawJSON"];
 RenameFile[temporary,marker,OverwriteTarget->True];
 <|"Stage"->"amplitudes_generated","Directory"->dir,"Graphs"->Length[selected],
   "Task"->batch["Task"],"VertexOrder"->batch["VertexOrder"]|>
];

generateTheoryBatch[theory_,export_,pairs_List,out_,config_,event_String]:=Module[{batches,failed},
 batches=timedStage["PrepareGenerationBatch",
  prepareTheoryGenerationTask[theory,export,#[[1]],#[[2]],out,config]& /@ pairs];
 failed=SelectFirst[batches,FailureQ,None];If[FailureQ[failed],Return[failed]];
 timedStage["ExecuteGenerationBatch",runGenerationBatches[batches,event]]
];
