(* Per-output cache. The output lock serializes writers. Only raw interchange
   files are copied, never Wolfram definitions, projections or final WCs. *)
$cacheRoot=None;
$cacheStaging=None;
$cacheStats=<||>;

cacheCount[name_]:=AssociateTo[$cacheStats,name->(Lookup[$cacheStats,name,0]+1)];

startIntermediateCache[out_,work_,identity_]:=(
 $cacheRoot=FileNameJoin[{out,".fm2-cache",identity}];
 $cacheStaging=FileNameJoin[{work,"cache-"<>CreateUUID[]}];
);

cacheFiles["Generation"]={"amplitudes.json","graphs-selected.json"};
cacheFiles["FORM"]={"result.out"};

cacheDigest[dir_,name_,files_]:=theoryIdentity[{name,
 Table[{f,toolHash[FileNameJoin[{dir,f}]]},{f,files}]}];

restoreIntermediate[kind_,key_String,dir_]:=Module[{name,entry,files,marker,digest,ok},
 If[!StringQ[$cacheRoot],Return[False]];
 name=kind<>"-"<>key;entry=FileNameJoin[{$cacheRoot,name}];
 files=cacheFiles[kind];marker=FileNameJoin[{entry,"digest"}];
 If[!DirectoryQ[entry],cacheCount[kind<>"Misses"];Return[False]];
 ok=Quiet@Check[
   digest=Import[marker,"Text"];
   StringQ[digest]&&StringLength[digest]===64&&
   AllTrue[files,FileType[FileNameJoin[{entry,#}]]===File&]&&
   digest===cacheDigest[entry,name,files]&&
   AllTrue[files,StringQ[CopyFile[FileNameJoin[{entry,#}],FileNameJoin[{dir,#}],OverwriteTarget->True]]&]&&
   digest===cacheDigest[dir,name,files],False];
 cacheCount[kind<>If[TrueQ[ok],"Hits","Rejected"]];
 TrueQ[ok]
];

stageIntermediate[kind_,key_String,dir_]:=Module[{name,entry,files,ok},
 If[!StringQ[$cacheStaging],Return[Null]];
 name=kind<>"-"<>key;entry=FileNameJoin[{$cacheStaging,name}];files=cacheFiles[kind];
 If[DirectoryQ[entry],Return[Null]];
 ok=Quiet@Check[
   CreateDirectory[entry,CreateIntermediateDirectories->True];
   AllTrue[files,StringQ[CopyFile[FileNameJoin[{dir,#}],FileNameJoin[{entry,#}]]]&]&&
   StringQ[Export[FileNameJoin[{entry,"digest"}],cacheDigest[dir,name,files],"Text"]],False];
 If[!TrueQ[ok],cacheCount["WriteErrors"]]
];

(* Promote only after the final source check and successful result publication. *)
publishIntermediates[]:=Module[{target,ok},
 If[!StringQ[$cacheStaging]||!DirectoryQ[$cacheStaging],Return[Null]];
 If[!DirectoryQ[$cacheRoot]&&!StringQ[Quiet@CreateDirectory[$cacheRoot,CreateIntermediateDirectories->True]],
  cacheCount["WriteErrors"];Return[Null]];
 Do[
  If[!FileExistsQ[FileNameJoin[{entry,"digest"}]],Continue[]];
  target=FileNameJoin[{$cacheRoot,FileNameTake[entry]}];
  ok=Quiet@Check[
    If[DirectoryQ[target],RenameDirectory[target,FileNameJoin[{$cacheStaging,"rejected-"<>CreateUUID[]}]]];
    StringQ[RenameDirectory[entry,target]],False];
  cacheCount[If[TrueQ[ok],"Published","WriteErrors"]],
  {entry,FileNames["*",$cacheStaging]}]
];
