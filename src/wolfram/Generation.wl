(* FeAmGen/QGRAF worker for the sole independent-action workflow. *)
ClearAll[prepareOffshellTask,finishOffshellTask];
generationWorkerSpec[config_,dir_]:=<|"Directory"->dir,
 "Command"->juliaCommand[config,{"-O1",FileNameJoin[{toolRoot[],"src","julia","worker.jl"}]}],
 "Environment"->{"FORM"->config["FORMExecutable"],"TFORM"->Lookup[config,"TFORMExecutable",""],
   "QGRAF"->config["QGRAFExecutable"],"FEAMMATCH2_REAL_QGRAF"->config["QGRAFExecutable"],
   "FEAMMATCH2_PYTHON"->config["PythonExecutable"],
   "FEAMMATCH2_GRAPH_HELPER"->FileNameJoin[{toolRoot[],"src","python","entry.py"}]}|>;

(* Overlap package loading and first compilation with basis resolution and
   theory export. Resume and intermediate-cache runs stay lazy. *)
prelaunchGenerationWorkers[plan_,config_,out_]:=Module[{groups,count},
 If[$generationWorkerCount===0||StringQ[$cacheRoot]||TrueQ[Lookup[config,"Resume",False]],Return[True]];
 groups=GatherBy[Select[plan["tasks"],#["loops"]>0||#["legs"]>=3&],#["loops"]&];
 count=Min[$generationWorkerCount,Max[0,Total[Length/@Lookup[#,"generator_vertex_orders"]]&/@groups]];
 If[count>0,launchGenerationWorkers[generationWorkerSpec[config,out],count],True]
];
(* Ignore only the dated header comment emitted by FeynRules. *)
ufoInputIdentity[file_]:=Module[{lines=Import[file,"Lines"]},
 If[Length[lines]>=3&&StringStartsQ[First[lines],"# This file was automatically created by FeynRules "]&&
    StringStartsQ[lines[[3]],"# Date: "],lines[[3]]="# Date: "];
 {FileNameTake[file],Hash[lines,"SHA256"]}
];
prepareOffshellTask[theory_Association,inputCard_Association,output_String,task_Association,vertexOrder_Integer,config_Association]:=Module[
 {root=ExpandFileName[output],dir,card,launcher,qgraf,python,helper,scripts,shim,shimText,job,
  identity,marker,previous,outputs,dependencies,prior,archive,policy,modelFiles,selected},
 dir=FileNameJoin[{root,"generated",task["id"]<>"_V"<>ToString[vertexOrder]}];
 If[!DirectoryQ[dir],CreateDirectory[dir,CreateIntermediateDirectories->True]];
 {launcher,qgraf,python}=Lookup[config,{"JuliaExecutable","QGRAFExecutable","PythonExecutable"},Missing[]];
 If[!AllTrue[{launcher,qgraf,python},StringQ[#]&&FileExistsQ[#]&],Return[fail["GeneratorToolchain","Declare JuliaExecutable, QGRAFExecutable and PythonExecutable."]]];
 helper=FileNameJoin[{toolRoot[],"src","python","entry.py"}];scripts=FileNameJoin[{toolRoot[],"src","julia"}];
 card=inputCard;
 policy=<|"schema"->"feammatch2.graph-policy.v1","matching_object"->Lookup[task,"matching_object","1LPI"],"light_fields"->card["fm2_light_fields"],
  "auxiliary_external_fields"->Lookup[card,"fm2_auxiliary_external_fields",{}],
  "external_only_fields"->Lookup[card,"fm2_external_only_fields",{}],
  "tadpole_free"->card["fm2_tadpole_free"],"zero_boundary_vertices"->card["fm2_zero_boundary_vertices"],"max_zero_vertices"->card["fm2_max_zero_vertices"],
  "compress_zero_momentum"->TrueQ[card["fm2_zero_momentum_compression"]],"zero_external_momenta"->TrueQ[config["ZeroExternalForPotentialTasks"]],"derivative_order"->task["momentum_order"]|>;
 If[TrueQ[policy["compress_zero_momentum"]]&&(!TrueQ[policy["zero_external_momenta"]]||task["momentum_order"]>0),Return[fail["GraphCompressionPolicy","Compression is allowed only for zero-external-momentum potential tasks."]]];
 AssociateTo[card,{"fm2_graph_policy"->policy,
  "fm2_qgraf_preselection"->TrueQ[Lookup[config,"QGRAFPreselection",True]]}];
 If[policy["zero_external_momenta"],
  AssociateTo[card,"momentum_symmetry"->Table[{"K"<>ToString[i],"0"},{i,task["legs"]}]]];
 dependencies=Join[{FileNameJoin[{DirectoryName[$packageFile],"Generation.wl"}],helper,launcher,qgraf},
  FileNames["*.jl",scripts],helperSourceFiles[],{python}];
 dependencies=Join[dependencies,Select[FileNameJoin[{FileNameJoin[{toolRoot[],"packages"}],#}]&/@{"Project.toml","Manifest.toml"},FileExistsQ]];
 modelFiles=Sort[FileNames["*.py",FileNameJoin[{root,"models",card["model_name"]}]]];
 identity=theoryIdentity[{theory["Identity"],card,Lookup[config,"PythonIdentity",<||>],Lookup[config,"ExternalSourceIdentity",None],
   toolHash/@dependencies,ufoInputIdentity/@modelFiles}];
 marker=FileNameJoin[{dir,"generation.json"}];outputs={"amplitudes.json","graphs-selected.json","graph-decisions.jsonl","zero-momentum-groups.json","graph-selection.request.json","graph-selection.response.json","qgraf.request.json","qgraf.response.json","model.qgraf.used"};
 If[TrueQ[card["fm2_qgraf_preselection"]],AppendTo[outputs,"qgraf.used.dat"]];
 If[FileExistsQ[marker],previous=Import[marker,"RawJSON"];
  If[Lookup[previous,"input_sha256",""]===identity&&And@@Table[FileExistsQ[FileNameJoin[{dir,f}]]&&Lookup[Lookup[previous,"output_sha256",<||>],f,""]===IntegerString[FileHash[FileNameJoin[{dir,f}],"SHA256"],16,64],{f,outputs}],
   Return[<|"Stage"->"amplitudes_generated","Directory"->dir,"Graphs"->previous["graphs"],"Task"->task["id"],"VertexOrder"->vertexOrder,"Cache"->"content_verified_hit"|>]]];
 If[FileExistsQ[marker],DeleteFile[marker]];
 If[restoreIntermediate["Generation",identity,dir],
  selected=Import[FileNameJoin[{dir,"graphs-selected.json"}],"RawJSON"];
  If[ListQ[selected],Return[<|"Stage"->"amplitudes_generated","Directory"->dir,"Graphs"->Length[selected],
    "Task"->task["id"],"VertexOrder"->vertexOrder,"Cache"->"verified_intermediate"|>]]];
 prior=Select[FileNames["*",dir],DirectoryQ[#]&&(StringEndsQ[#,"_amplitudes"]||StringEndsQ[#,"_visuals"])&];
 If[prior=!={},archive=FileNameJoin[{dir,"previous-generations",CreateUUID[]}];CreateDirectory[archive,CreateIntermediateDirectories->True];
  Do[RenameDirectory[path,FileNameJoin[{archive,FileNameTake[path]}]],{path,prior}]];
 AssociateTo[card,"fm2_helper_task_id"->(task["id"]<>"-V"<>ToString[vertexOrder]<>"-"<>CreateUUID[])];
 (* YAML.jl rejects literal tab indentation even for JSON flow documents. *)
 Export[FileNameJoin[{dir,"process.json"}],StringReplace[ExportString[card,"RawJSON"],"\t"->"  "],"Text"];
 shim=FileNameJoin[{dir,"qgraf"}];
 shimText="#!"<>python<>"\nimport sys,json,hashlib\nfrom pathlib import Path\nsys.path.insert(0,"<>ExportString[DirectoryName[helper],"RawJSON"]<>")\nimport entry\np=Path('model.qgraf')\nr={'schema':'feammatch2.helper-request.v1','task_id':"<>ExportString[card["fm2_helper_task_id"]<>"-qgraf","RawJSON"]<>",'action':'qgraf-run','directory':str(Path.cwd()),'executable':"<>ExportString[qgraf,"RawJSON"]<>",'response_file':str(Path('qgraf.response.json').resolve()),'inputs':[{'path':str(f.resolve()),'sha256':entry.sha(f)} for f in (p,Path('qgraf.dat'),Path('process.json'))]}\nPath('qgraf.request.json').write_text(json.dumps(r))\nsys.argv=['entry','--request','qgraf.request.json']\nraise SystemExit(entry.main())\n";
 Export[shim,StringReplace[shimText,"\\/"->"/"],"Text"];job=runExternal[{"/bin/chmod","+x",shim},dir,"qgraf-shim"];If[FailureQ[job],Return[job]];
 Join[generationWorkerSpec[config,dir],<|"Stage"->"generation_prepared","Task"->task["id"],"VertexOrder"->vertexOrder,
   "TaskID"->card["fm2_helper_task_id"],
   "Card"->FileNameJoin[{dir,"process.json"}],"Models"->FileNameJoin[{root,"models"}],
   "Marker"->marker,"Identity"->identity,"Outputs"->outputs|>]
];

finishOffshellTask[batch_Association]:=Module[
 {dir=batch["Directory"],response,selected,hashes,marker=batch["Marker"],temporary,timing},
 Do[response=validateHelperResponse[FileNameJoin[{dir,stem<>".request.json"}],FileNameJoin[{dir,stem<>".response.json"}]];
  If[FailureQ[response],Return[response,Module]],{stem,{"qgraf","graph-selection"}}];
 selected=Import[FileNameJoin[{dir,"graphs-selected.json"}],"RawJSON"];
 If[!ListQ[selected]||!AllTrue[batch["Outputs"],FileExistsQ[FileNameJoin[{dir,#}]]&],
  Return[fail["GenerationOutputs","A completed Julia batch is missing required artifacts."]]];
 hashes=Association[Map[#->toolHash[FileNameJoin[{dir,#}]]&,batch["Outputs"]]];
 temporary=marker<>".tmp-"<>CreateUUID[];
 Export[temporary,<|"input_sha256"->batch["Identity"],"graphs"->Length[selected],"output_sha256"->hashes|>,"RawJSON"];
 RenameFile[temporary,marker,OverwriteTarget->True];
 timing=Quiet@Check[Import[FileNameJoin[{dir,"generation-timing.json"}],"RawJSON"],$Failed];
 If[AssociationQ[timing]&&Lookup[timing,"TaskID",None]===batch["TaskID"],
  AssociateTo[$runDetails,"GenerationTimings"->Append[Lookup[$runDetails,"GenerationTimings",{}],
    Join[timing,KeyTake[batch,{"Task","VertexOrder"}],<|"Graphs"->Length[selected]|>]]]];
 stageIntermediate["Generation",batch["Identity"],dir];
 <|"Stage"->"amplitudes_generated","Directory"->dir,"Graphs"->Length[selected],
   "Task"->batch["Task"],"VertexOrder"->batch["VertexOrder"]|>
];

$overlappedIntegrations=0;
generateTheoryBatch[theory_,export_,pairs_List,out_,config_,event_String,consume_:None]:=Module[{batches,failed,interaction,derivativeFree},
 If[pairs==={},Return[{}]];
 interaction=scalarActionTheory[theory,theory["Lagrangian"]-freeScalarAction[theory]];
 If[FailureQ[interaction],Return[interaction]];
 derivativeFree=AllTrue[interaction["Terms"],#["Coefficient"]===0||#["DerivativeOrder"]===0&];
 batches=timedStage["PrepareGenerationBatch",
  prepareTheoryGenerationTask[theory,export,#[[1]],#[[2]],out,config,derivativeFree]& /@ pairs];
 failed=SelectFirst[batches,FailureQ,None];If[FailureQ[failed],Return[failed]];
 timedStage[If[consume===None,"ExecuteGenerationBatch","GenerationIntegrationBatch"],
   runGenerationBatches[batches,event,consume]]
];

(* All three routes share the scheduler. Persist full evidence at the task
   directory and keep just the Laurent result in the ordered batch. *)
integratedTheoryBatch[theory_,export_,pairs_List,out_,config_,artifact_String]:=Module[
 {isUV=artifact==="independent-hard",integrate},
 integrate[generated_,i_]:=Module[{process=pairs[[i,1]],r},
  Print["FORM integration ",process["id"]," V",generated["VertexOrder"]," (",generated["Graphs"]," graphs)"];
  r=timedStage[If[isUV,"IntegrateUVTask","IntegrateInsertionTask"],
    IntegrateTheoryTask[theory,export,generated,process,config]];
  If[FailureQ[r],Return[r]];
  writeResultArtifact[generated["Directory"],artifact,r];
  Join[generated,<|"LaurentExpression"->r["LaurentExpression"]|>]
 ];
 generateTheoryBatch[theory,export,pairs,out,config,If[isUV,"GenerateUVTask","GenerateInsertionTask"],integrate]
];
