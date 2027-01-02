(* Shared preparation, validation and provenance for serial and parallel FORM. *)
$formAdapterHash=None;
$formAssetDigestCache=None;
formAdapterHash[]:=IntegerString[Hash[Import[$packageFile,"Text"]<>
 StringJoin[Import[#,"Text"]&/@FileNames["*.wl",DirectoryName[$packageFile]]],"SHA256"],16,64];
formStatsAdd[key_,delta_]:=If[AssociationQ[$formExecutionStats],
 AssociateTo[$formExecutionStats,key->(Lookup[$formExecutionStats,key,0]+delta)]];
formAssetDigest[path_]:=Module[{expanded=ExpandFileName[path],digest},
 If[AssociationQ[$formAssetDigestCache]&&KeyExistsQ[$formAssetDigestCache,expanded],
  Return[$formAssetDigestCache[expanded]]];
 digest=If[DirectoryQ[expanded],Association[Map[
  StringDrop[#,StringLength[expanded]+1]->toolHash[#]&,
  Select[FileNames["*",expanded,Infinity],FileType[#]===File&]]],toolHash[expanded]];
 If[AssociationQ[$formAssetDigestCache],AssociateTo[$formAssetDigestCache,expanded->digest]];
 digest
];

prepareFORMJob[source_String,config_Association]:=Catch[Module[
 {exe,root,job,assets,roAssets,paths,copyPaths,name,path,cacheActive,key,cached,output,valid,retain,exeHash,sourcePath,started=AbsoluteTime[]},
 exe=Lookup[config,"FORMExecutable",None];root=Lookup[config,"WorkingDirectory",None];
 If[!StringQ[exe]||!FileExistsQ[exe]||!StringQ[root],
  Throw[fail["Configuration","Declare FORMExecutable and WorkingDirectory."],"FM2FORMPrepare"]];
 exe=ExpandFileName[exe];exeHash=formAssetDigest[exe];
 assets=Lookup[config,"Assets",<||>];roAssets=Lookup[config,"ReadOnlyAssets",<||>];
 retain=TrueQ[Lookup[config,"RetainAssetCopies",True]];
 If[!AssociationQ[assets]||!AssociationQ[roAssets],Throw[fail["Assets","Assets must map safe local names to files or directories."],"FM2FORMPrepare"]];
 paths=<||>;copyPaths=<||>;
 Do[
  If[!StringQ[name]||name===""||name==="."||StringContainsQ[name,{"..","/","\\"}],
   Throw[fail["Assets","Asset names must be local basenames."],"FM2FORMPrepare"]];
  path=assets[name];
  If[!StringQ[path]||!FileExistsQ[path],
   Throw[fail["Assets","A declared external asset does not exist."],"FM2FORMPrepare"]];
  path=ExpandFileName[path];
  AssociateTo[paths,name-><|"source"->path,"sha256"->formAssetDigest[path]|>];
  AssociateTo[copyPaths,name->path],
  {name,Keys[assets]}];
 Do[
  If[!StringQ[name]||name===""||name==="."||StringContainsQ[name,{"..","/","\\"}],
   Throw[fail["Assets","Asset names must be local basenames."],"FM2FORMPrepare"]];
  path=roAssets[name];
  If[!StringQ[path]||!FileExistsQ[path],
   Throw[fail["Assets","A declared external asset does not exist."],"FM2FORMPrepare"]];
  path=ExpandFileName[path];
  AssociateTo[paths,name-><|"source"->path,"sha256"->formAssetDigest[path],"read_only_ref"->True|>],
  {name,Keys[roAssets]}];
 cacheActive=TrueQ[Lookup[config,"ReuseFORMTasks",True]]&&AssociationQ[$formTaskCache]&&StringContainsQ[source,"#write <result.out>"];
 key=If[cacheActive,theoryIdentity[{source,exe,exeHash,paths,retain}],None];
 If[cacheActive&&KeyExistsQ[$formTaskCache,key],cached=$formTaskCache[key];
  job=cached["Manifest"]["directory"];output=FileNameJoin[{job,"result.out"}];sourcePath=FileNameJoin[{job,"job.frm"}];
  valid=FileExistsQ[output]&&FileExistsQ[sourcePath]&&
    toolHash[output]===cached["OutputSHA256"]&&toolHash[sourcePath]===cached["Manifest"]["source_sha256"];
  If[valid,formStatsAdd["Hits",1];formStatsAdd["PreparationSeconds",N[AbsoluteTime[]-started]];
   Throw[Join[cached["Manifest"],<|"Cache"->"same_run_verified_hit","OutputSHA256"->cached["OutputSHA256"]|>],"FM2FORMPrepare"]]];
 <|"Source"->source,"Executable"->exe,"ExecutableHash"->exeHash,"Root"->ExpandFileName[root],
  "Assets"->paths,"CopyAssets"->copyPaths,"RetainAssets"->retain,"Key"->key,"PreparationStarted"->started|>
],"FM2FORMPrepare"];

stageFORMJob[prepared_]:=Module[{root=prepared["Root"],dir,copyAssets=Lookup[prepared,"CopyAssets",<||>],path,source,seconds},
 If[!DirectoryQ[root],CreateDirectory[root,CreateIntermediateDirectories->True]];
 dir=FileNameJoin[{root,"form-"<>CreateUUID[]}];CreateDirectory[dir];
 Do[path=copyAssets[name];If[DirectoryQ[path],CopyDirectory[path,FileNameJoin[{dir,name}]],CopyFile[path,FileNameJoin[{dir,name}]]],
  {name,Keys[copyAssets]}];
 source=FileNameJoin[{dir,"job.frm"}];Export[source,prepared["Source"],"Text"];
 If[!FileExistsQ[source],Return[fail["FORMSource","Could not write the FORM job."]]];
 seconds=N[AbsoluteTime[]-prepared["PreparationStarted"]];formStatsAdd["PreparationSeconds",seconds];
 Join[prepared,<|"Directory"->dir,"PreparationSeconds"->seconds|>]
];

executeSingleFORMJob[job_]:=Module[{dir=job["Directory"],result,started=AbsoluteTime[],seconds},
 result=Quiet@Check[RunProcess[{job["Executable"],"job.frm"},All,ProcessDirectory->dir],$Failed];
 seconds=N[AbsoluteTime[]-started];
 If[!AssociationQ[result],Return[fail["Process","FORM failed to start."]]];
 Export[FileNameJoin[{dir,"stdout.log"}],result["StandardOutput"],"Text"];
 Export[FileNameJoin[{dir,"stderr.log"}],result["StandardError"],"Text"];
 <|"ExitCode"->result["ExitCode"],"ProcessSeconds"->seconds|>
];

executeFORMJobs[jobs_,workers_,config_]:=Module[{python,result,responses,started},
 If[jobs==={},Return[{}]];
 If[workers===1||Length[jobs]===1,Return[executeSingleFORMJob /@ jobs]];
 python=Lookup[config,"PythonExecutable",None];
 If[!StringQ[python]||!FileExistsQ[python],Return[fail["FORMParallelPython","Declare PythonExecutable for parallel FORM."]]];
 started=AbsoluteTime[];
 result=Quiet@Check[RunProcess[{python,FileNameJoin[{toolRoot[],"src","python","form_jobs.py"}]},All,
   ExportString[<|"workers"->workers,"jobs"->({#["Executable"],#["Directory"]}& /@ jobs)|>,"RawJSON"]],$Failed];
 formStatsAdd["ParallelGroups",1];formStatsAdd["ParallelWallSeconds",N[AbsoluteTime[]-started]];
 If[!AssociationQ[result]||result["ExitCode"]=!=0,Return[Failure["FORMParallel",<|
  "MessageTemplate"->"Could not execute the parallel FORM batch.","ProcessResult"->result|>]]];
 responses=Quiet@Check[ImportString[result["StandardOutput"],"RawJSON"],$Failed];
 If[!ListQ[responses]||Length[responses]=!=Length[jobs]||!AllTrue[responses,
    AssociationQ[#]&&IntegerQ[#["ExitCode"]]&&NumericQ[#["ProcessSeconds"]]&],
   Return[fail["FORMParallelResponse","Invalid result from the FORM batch runner."]]];
 responses
];

finishFORMJob[job_,result_]:=Module[
 {dir=job["Directory"],manifest,path,output,key=job["Key"],started=AbsoluteTime[],seconds},
 If[FailureQ[result],Return[result]];
 manifest=<|"schema"->"feammatch2.form-stage.v1","directory"->dir,
  "adapter_sha256"->If[StringQ[$formAdapterHash],$formAdapterHash,formAdapterHash[]],
  "exit_code"->result["ExitCode"],"source_sha256"->toolHash[FileNameJoin[{dir,"job.frm"}]],
  "executable"->job["Executable"],"executable_sha256"->job["ExecutableHash"],"assets"->job["Assets"],
  "asset_copies_retained"->job["RetainAssets"]|>;
 Export[FileNameJoin[{dir,"manifest.json"}],manifest,"RawJSON"];
 If[!job["RetainAssets"],Do[path=FileNameJoin[{dir,name}];
  If[DirectoryQ[path],DeleteDirectory[path,DeleteContents->True],If[FileExistsQ[path],DeleteFile[path]]],{name,Keys[Lookup[job,"CopyAssets",<||>]]}]];
 If[result["ExitCode"]=!=0,Return[Failure["FORMFailed",<|"MessageTemplate"->"FORM returned a nonzero exit code.",
  "Directory"->dir,"ExitCode"->result["ExitCode"]|>]]];
 output=FileNameJoin[{dir,"result.out"}];
 If[StringContainsQ[job["Source"],"#write <result.out>"]&&!FileExistsQ[output],
  Return[Failure["Output",<|"MessageTemplate"->"FORM did not write the declared output.","Directory"->dir|>]]];
 If[StringQ[key]&&FileExistsQ[output],
  If[TrueQ[Lookup[result,"Restored",False]],
   AssociateTo[manifest,"Cache"->"verified_intermediate"],
   stageIntermediate["FORM",key,dir]];
  AssociateTo[$formTaskCache,key-><|"Manifest"->manifest,"OutputSHA256"->toolHash[output]|>]];
 seconds=N[AbsoluteTime[]-started];
 formStatsAdd[If[TrueQ[Lookup[result,"Restored",False]],"Hits","Executed"],1];formStatsAdd["ProcessSeconds",result["ProcessSeconds"]];
 formStatsAdd["FinalizationSeconds",seconds];
 formStatsAdd["ExecutionSeconds",job["PreparationSeconds"]+result["ProcessSeconds"]+seconds];
 manifest
];

runFORMBatch[requests_List,workers_Integer]:=Catch[Module[
 {prepared,staged={},indices={},aliases=<||>,pending=<||>,results,job,key,responses,index},
 results=ConstantArray[None,Length[requests]];
 Do[
  prepared=prepareFORMJob@@requests[[index]];
  If[FailureQ[prepared],Throw[prepared,"FM2FORMBatch"]];
  If[KeyExistsQ[prepared,"Cache"],results[[index]]=prepared;Continue[]];
  key=prepared["Key"];
  If[StringQ[key]&&KeyExistsQ[pending,key],
   formStatsAdd["PreparationSeconds",N[AbsoluteTime[]-prepared["PreparationStarted"]]];
   AssociateTo[aliases,index->pending[key]];Continue[]];
  job=stageFORMJob[prepared];If[FailureQ[job],Throw[job,"FM2FORMBatch"]];
  If[StringQ[key]&&restoreIntermediate["FORM",key,job["Directory"]],
   results[[index]]=finishFORMJob[job,<|"ExitCode"->0,"ProcessSeconds"->0.,"Restored"->True|>];
   Continue[]];
  If[StringQ[key],AssociateTo[pending,key->index]];
  AppendTo[indices,index];AppendTo[staged,job],
  {index,Length[requests]}];
 responses=executeFORMJobs[staged,workers,If[requests==={},<||>,requests[[1,2]]]];
 If[FailureQ[responses],Throw[responses,"FM2FORMBatch"]];
 Do[results[[indices[[i]]]]=finishFORMJob[staged[[i]],responses[[i]]],{i,Length[staged]}];
 If[AnyTrue[results,FailureQ],Throw[SelectFirst[results,FailureQ],"FM2FORMBatch"]];
 KeyValueMap[Function[{alias,original},
  formStatsAdd["Hits",1];
  results[[alias]]=Join[results[[original]],<|"Cache"->"same_run_verified_hit",
   "OutputSHA256"->toolHash[FileNameJoin[{results[[original]]["directory"],"result.out"}]]|>]],aliases];
 results
],"FM2FORMBatch"];

RunFORMTask[source_String,config_Association]:=Module[{results=runFORMBatch[{{source,config}},1]},
 If[FailureQ[results],results,First[results]]];
