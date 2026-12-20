(* Authoritative configuration and preflight: no Python is needed to inspect dependencies. *)
ClearAll[toolRoot,toolHash,findTool,resolveToolchain,toolProcess,helperSourceFiles,runPythonHelper];
toolRoot[]:=DirectoryName[$packageFile,3];
toolHash[path_String]:=IntegerString[FileHash[path,"SHA256"],16,64];
findTool[names_List]:=Module[{dirs,paths},
 dirs=StringSplit[Replace[Environment["PATH"],Except[_String]->""],If[$OperatingSystem==="Windows",";",":"]];
 paths=Flatten[Table[FileNameJoin[{dir,name}],{name,names},{dir,dirs}]];
 SelectFirst[paths,FileExistsQ[#]&&FileType[#]===File&,Missing["NotFound"]]
];
resolveToolchain[configuration_Association]:=Module[{config=configuration,env,commands,value,p},
 config=KeySelect[config,Function[key,config[key]=!=""]];
 env=<|"WolframExecutable"->"FEAMMATCH2_WOLFRAM","FORMExecutable"->"FEAMMATCH2_FORM","TFORMExecutable"->"FEAMMATCH2_TFORM","PythonExecutable"->"FEAMMATCH2_PYTHON",
 "JuliaExecutable"->"FEAMMATCH2_JULIA","QGRAFExecutable"->"FEAMMATCH2_QGRAF","FeynRulesDirectory"->"FEYNRULES_DIRECTORY","ABC4EFTDirectory"->"FEAMMATCH2_ABC4EFT"|>;
 KeyValueMap[If[!KeyExistsQ[config,#1]&&StringQ[Environment[#2]]&&Environment[#2]=!="",AssociateTo[config,#1->Environment[#2]]]&,env];
 config=DefaultToolchain[config];
 commands=<|"WolframExecutable"->{"WolframKernel","MathKernel","math"},"FORMExecutable"->{"form"},
 "PythonExecutable"->{"python3"},"JuliaExecutable"->{"julia"},"QGRAFExecutable"->{"qgraf"}|>;
 KeyValueMap[If[!KeyExistsQ[config,#1],p=findTool[#2];If[StringQ[p],AssociateTo[config,#1->p]]]&,commands];
 If[!KeyExistsQ[config,"WolframExecutable"],p=SelectFirst[{FileNameJoin[{$InstallationDirectory,"MacOS","WolframKernel"}],
 "/Applications/Wolfram.app/Contents/MacOS/WolframKernel","/Applications/Mathematica.app/Contents/MacOS/WolframKernel"},FileExistsQ,Missing[]];
 If[StringQ[p],AssociateTo[config,"WolframExecutable"->p]]];
 Do[value=Lookup[config,key,Missing[]];If[StringQ[value]&&value=!="",
  If[MemberQ[Keys[commands],key]&&!StringContainsQ[value,{"/","\\"}],p=findTool[{value}];If[StringQ[p],value=p]];
  AssociateTo[config,key->ExpandFileName[value]]],{key,Join[Keys[commands],{"TFORMExecutable","FeynRulesDirectory","ABC4EFTDirectory","OPITeRDirectory","SunsetHeader"}]}];
 Join[config,<|"JuliaProject"->FileNameJoin[{toolRoot[],"packages","Project.toml"}]|>]
];
toolShellWord[text_String]:="'"<>StringReplace[text,"'"->"'\\''"]<>"'";
toolProcess[command_List]:=Module[{directory,stdout,stderr,code,result},
 If[$OperatingSystem==="Windows",Return[Quiet[Check[TimeConstrained[RunProcess[command],60,$Failed],$Failed]]]];
 directory=CreateDirectory[];
 stdout=FileNameJoin[{directory,"stdout"}];stderr=FileNameJoin[{directory,"stderr"}];
 code=Run[StringRiffle[toolShellWord/@command," "]<>" > "<>toolShellWord[stdout]<>" 2> "<>toolShellWord[stderr]];
 result=<|"ExitCode"->code,"StandardOutput"->Import[stdout,"Text"],"StandardError"->Import[stderr,"Text"]|>;
 DeleteDirectory[directory,DeleteContents->True];result
];
helperSourceFiles[]:=Sort[FileNames["*.py",FileNameJoin[{toolRoot[],"src","python"}]]];

validateHelperResponse[path_String,responsePath_String]:=Module[{request,response,valid,artifacts,required,sources},
 request=Quiet[Check[Import[path,"RawJSON"],$Failed]];response=Quiet[Check[Import[responsePath,"RawJSON"],$Failed]];
 If[!AssociationQ[request]||!AssociationQ[response],Return[fail["HelperResponse","Missing or malformed helper request/response."]]];
 valid=Lookup[request,"schema",""]==="feammatch2.helper-request.v1"&&StringQ[Lookup[request,"task_id",Missing[]]]&&
 Lookup[response,"schema",""]==="feammatch2.helper-response.v1"&&Lookup[response,"task_id",""]===request["task_id"]&&
 Lookup[response,"action",""]===request["action"]&&Lookup[response,"request_sha256",""]===toolHash[path]&&Lookup[response,"status",""]==="ok";
 artifacts=Lookup[response,"artifacts",Missing[]];
 valid=valid&&ListQ[artifacts]&&AllTrue[artifacts,AssociationQ[#]&&StringQ[Lookup[#,"path",Missing[]]]&&
 FileExistsQ[#["path"]]&&Lookup[#,"sha256",""]===toolHash[#["path"]]&];
 required=Switch[request["action"],"capabilities",{},"normalize-ufo",{"ufo-metadata.json","ufo-normalization.json"},
 "select-graphs",{"graphs-selected.json","zero-momentum-groups.json","graph-decisions.jsonl"},"qgraf-run",{"model.qgraf.used"},_,{"unsupported action"}];
 If[ListQ[artifacts],valid=valid&&Complement[required,FileNameTake/@Lookup[artifacts,"path",{}]]==={}];
 sources=Association[Map[FileNameTake[#]->toolHash[#]&,helperSourceFiles[]]];
 valid=valid&&Lookup[response,"helper_sources",<||>]===sources;
 If[!TrueQ[valid],Return[Failure["HelperContract",<|"MessageTemplate"->"Helper response identity, status or artifacts failed validation.","Request"->path,"Response"->responsePath|>]]];
 response
];
runPythonHelper[action_String,payload_Association,inputs_List,directory_String,stem_String,config_Association]:=Module[
 {request,path,responsePath,helper,job,response},
 If[!DirectoryQ[directory],CreateDirectory[directory,CreateIntermediateDirectories->True]];
 path=FileNameJoin[{ExpandFileName[directory],stem<>".request.json"}];responsePath=FileNameJoin[{ExpandFileName[directory],stem<>".response.json"}];
 request=Join[payload,<|"schema"->"feammatch2.helper-request.v1","task_id"->(stem<>"-"<>CreateUUID[]),"action"->action,
 "response_file"->responsePath,"inputs"->Map[<|"path"->ExpandFileName[#],"sha256"->toolHash[#]|>&,inputs]|>];
 Export[path,request,"RawJSON"];
 helper=FileNameJoin[{toolRoot[],"src","python","entry.py"}];
 job=runExternal[{config["PythonExecutable"],helper,"--request",path},ExpandFileName[directory],stem];
 If[FailureQ[job],Return[job]];
 response=validateHelperResponse[path,responsePath];If[FailureQ[response],Return[response]];
 Join[response,<|"RequestFile"->path,"ResponseFile"->responsePath|>]
];

toolchainRuntimeChecks[config_]:=Join[{"FORMRuntime","JuliaPackages","PythonCapabilities","QGRAFRuntime"},
 If[KeyExistsQ[config,"TFORMExecutable"],{"TFORMRuntime"},{}]];
juliaCommand[config_,args_List]:=Join[{config["JuliaExecutable"],"--startup-file=no",
 "--project="<>FileNameJoin[{toolRoot[],"packages"}]},args];
qgrafProbe[config_]:=toolProcess[{config["PythonExecutable"],
 FileNameJoin[{toolRoot[],"src","python","toolchain_cli.py"}],"probe-qgraf",config["QGRAFExecutable"]}];
readPackageVersion[path_,key_]:=Module[{q=FromCharacterCode[34]},
 If[StringQ[path]&&FileExistsQ[path],
  FirstCase[StringCases[Import[path,"Text"],key~~Whitespace...~~"="~~Whitespace...~~q~~v:Except[q]..~~q:>v],_String,Null],Null]
];
toolchainRuntimeKeys={"FeAmGenSourceDirectory","JuliaDependencySources","PythonIdentity","JuliaVersion","FeAmGenVersion"};
toolchainProbeFingerprint[config_]:=Module[{keys,env,project,extra,files},
 keys={"WolframExecutable","FORMExecutable","TFORMExecutable","PythonExecutable","JuliaExecutable","QGRAFExecutable",
  "FeynRulesDirectory","ABC4EFTDirectory","OPITeRDirectory","SunsetHeader"};
 env={"PATH","HOME","FEAMMATCH2_JULIA","JULIA_PROJECT","JULIA_DEPOT_PATH","JULIA_LOAD_PATH",
  "PYTHONHOME","PYTHONPATH","VIRTUAL_ENV","CONDA_PREFIX","FORMPATH"};
 project=Lookup[config,"JuliaProject",None];
 If[!StringQ[project]||!FileExistsQ[project]||!StringQ[Lookup[config,"JuliaExecutable",None]]||
    !FileExistsQ[config["JuliaExecutable"]],Return[None]];
 extra=Join[{project,config["JuliaExecutable"]},FileNames["Manifest*.toml",DirectoryName[project]],
  Lookup[config,"JuliaDependencySources",{}],helperSourceFiles[],
  If[DirectoryQ[config["OPITeRDirectory"]],Select[FileNames["*",config["OPITeRDirectory"],Infinity],FileType[#]===File&],{}]];
 If[!AllTrue[extra,FileExistsQ],Return[None]];
 theoryIdentity[{KeySort[KeyTake[config,keys]],KeySort[externalSourceSnapshot[config]],toolHash/@Sort[DeleteDuplicates[extra]],
  {#,Environment[#]}& /@ env,$SystemID,$Version}]
];

reusableToolchainCheck[previous_,config_]:=Module[{prior,observed,fingerprint},
 If[!AssociationQ[previous]||!TrueQ[previous["passed"]]||previous["mode"]=!="full"||
    !AssociationQ[previous["config"]]||!AssociationQ[previous["checks"]],Return[None]];
 If[!AllTrue[toolchainRuntimeChecks[config],TrueQ[previous["checks"][#]["passed"]]&],Return[None]];
 prior=KeyTake[previous["config"],toolchainRuntimeKeys];
 observed=Join[config,prior];fingerprint=toolchainProbeFingerprint[observed];
 If[StringQ[fingerprint]&&fingerprint===previous["probe_fingerprint"],prior,None]
];

probeLine[output_,prefix_]:=StringDrop[SelectFirst[
 StringSplit[output,{"\r\n","\n","\r"}],StringStartsQ[#,prefix]&,prefix],StringLength[prefix]];

Options[CheckToolchain]={"Mode"->"full","Probe"->True,"RequireABC4EFT"->False,"PreviousCheck"->None};
CheckToolchain[configuration_Association:<||>,OptionsPattern[]]:=Module[
 {config=resolveToolchain[configuration],mode=OptionValue["Mode"],probe=TrueQ[OptionValue["Probe"]],checks=<||>,required,
 keys={"WolframExecutable","FORMExecutable","PythonExecutable","JuliaExecutable","QGRAFExecutable"},path,ok,message,r,files,missing,assets,expected,damaged,
 directory,capability,version,commands,report,rawSettings,maxN,maxE,tables,reused=None,fingerprint=None,output,dependencies},
 If[!MemberQ[{"full","plan"},mode],Return[fail["ToolchainMode","Mode must be full or plan."]]];
 required=If[mode==="plan",{"WolframExecutable"},Join[keys,{"FeynRulesDirectory","OPITeRDirectory","SunsetHeader"}]];
 If[mode==="full"&&KeyExistsQ[config,"TFORMExecutable"],AppendTo[keys,"TFORMExecutable"];AppendTo[required,"TFORMExecutable"]];
 If[TrueQ[OptionValue["RequireABC4EFT"]],AppendTo[required,"ABC4EFTDirectory"]];
 Do[path=Lookup[config,key,Missing[]];ok=StringQ[path]&&FileExistsQ[path];message=If[ok,"available","missing; configure "<>key];
  If[ok&&MemberQ[keys,key],ok=FileType[path]===File;
   If[ok&&$OperatingSystem=!="Windows",With[{permission=Lookup[Association[FileInformation[path]],"UnixPermissionsCode",None]},
    ok=StringQ[permission]&&BitAnd[FromDigits[permission,8],8^^111]=!=0]];
   message=If[ok,"executable available","not an executable file"]];
  If[ok&&key==="FeynRulesDirectory",ok=DirectoryQ[path]&&FileExistsQ[FileNameJoin[{path,"FeynRules.m"}]];message=If[ok,"FeynRules.m available","missing FeynRules.m"]];
  If[ok&&key==="ABC4EFTDirectory",ok=DirectoryQ[path]&&FileExistsQ[FileNameJoin[{path,"Kernel","init.m"}]];message=If[ok,"ABC4EFT init.m available; physical-basis queries run before diagram generation","missing Kernel/init.m"]];
  If[ok&&key==="SunsetHeader",ok=FileType[path]===File;message=If[ok,"sunset header available","must be a file"]];
  If[ok&&key==="OPITeRDirectory",
   files={"opiter.frm","tenred.prc","tenredisym.prc","PrtCanonicalize.prc","gamma_algebra.h","opitersettings.dat"};
   missing=Select[files,!FileExistsQ[FileNameJoin[{path,#}]]&];
   If[!MemberQ[missing,"opitersettings.dat"],rawSettings=Import[FileNameJoin[{path,"opitersettings.dat"}],"Text"];
    maxN=StringCases[rawSettings,RegularExpression["#define\\s+MaxN\\s+\"([0-9]+)\""]->"$1"];
    maxE=StringCases[rawSettings,RegularExpression["#define\\s+MaxE\\s+\"([0-9]+)\""]->"$1"];
    If[Length[maxN]===1&&Length[maxE]===1,maxN=FromDigits[First[maxN]];maxE=FromDigits[First[maxE]];
     tables=Join[("projectors/Prt_table"<>ToString[#]<>".h"&)/@Range[2,maxN,2],
       ("grammatrix/invgram_table"<>ToString[#]<>".frm"&)/@Range[2,maxE],{"projectors/projectors_2_16.frm"},If[maxN>=16,{"projectors/projectors_18_20.frm"},{}]];
     missing=Join[missing,Select[tables,!FileExistsQ[FileNameJoin[{path,#}]]&]],AppendTo[missing,"valid MaxN/MaxE"]]];
   ok=missing==={};message=If[ok,"OPITeR tables available","missing: "<>StringRiffle[missing,", "]]];
  AssociateTo[checks,key-><|"passed"->TrueQ[ok],"status"->If[TrueQ[ok],"passed","failed"],"path"->If[StringQ[path],path,Null],"message"->message|>],{key,required}];
 If[mode==="full",assets=Quiet[Check[Import[FileNameJoin[{toolRoot[],"packages","assets-manifest.json"}],"RawJSON"],$Failed]];expected=<||>;
  If[AssociationQ[assets],
   If[config["OPITeRDirectory"]===DefaultToolchain[]["OPITeRDirectory"],expected=Association[KeyValueMap[FileNameJoin[{toolRoot[],"packages","opiter",#1}]->#2&,assets["opiter"]["files"]]]];
   If[config["SunsetHeader"]===DefaultToolchain[]["SunsetHeader"],AssociateTo[expected,DefaultToolchain[]["SunsetHeader"]->assets["sunset"]["sha256"]]]];
  damaged=If[AssociationQ[assets],Select[Keys[expected],!FileExistsQ[#]||toolHash[#]=!=expected[#]&],{"asset manifest"}];
  AssociateTo[checks,"BundledAssetIntegrity"-><|"passed"->(damaged==={}),"status"->If[damaged==={},"passed","failed"],"files_checked"->Length[expected],"message"->If[damaged==={},"bundled hashes verified",StringRiffle[damaged,", "]]|>]];
 If[mode==="full"&&probe&&And@@Lookup[Values[checks],"passed"],reused=reusableToolchainCheck[OptionValue["PreviousCheck"],config]];
 If[AssociationQ[reused],
  config=Join[config,reused];checks=Join[checks,KeyTake[OptionValue["PreviousCheck"]["checks"],toolchainRuntimeChecks[config]]]];
 If[mode==="full"&&probe&&!AssociationQ[reused],
  commands=<|"FORMRuntime"->{"FORMExecutable",{"-v"},None},
    "JuliaPackages"->{"JuliaExecutable",{"-e","using FeAmGen, JLD2, YAML; Base.pkgversion(FeAmGen) == v\"1.1.5\" || error(\"FeAmGen 1.1.5 is required\"); println(\"FEAMMATCH2_PACKAGES_OK\"); println(\"FM2_JULIA_VERSION=\", VERSION); println(\"FM2_FEAMGEN_VERSION=\", Base.pkgversion(FeAmGen)); println(\"FEAMMATCH2_FEAMGEN_ROOT=\", dirname(dirname(pathof(FeAmGen)))); println(\"FEAMMATCH2_JULIA_EXE=\", Base.julia_cmd().exec[1]); println(\"FEAMMATCH2_JULIA_PROJECT=\", Base.active_project()); for pkg in (JLD2, YAML); println(\"FEAMMATCH2_JULIA_DEP=\", pathof(pkg)); end"},"FEAMMATCH2_PACKAGES_OK"}|>;
  If[KeyExistsQ[config,"TFORMExecutable"],AssociateTo[commands,"TFORMRuntime"->{"TFORMExecutable",{"-v"},None}]];
  r=If[TrueQ[checks["QGRAFExecutable"]["passed"]],qgrafProbe[config],$Failed];
  version=If[AssociationQ[r],FirstCase[StringCases[r["StandardOutput"]<>r["StandardError"],
    RegularExpression["(?i)qgraf-[0-9]+[.][0-9]+([.][0-9]+)?"]],_String,Null],Null];
  AssociateTo[checks,"QGRAFRuntime"-><|"passed"->StringQ[version],"message"->version|>];
  KeyValueMap[Function[{name,spec},
   If[TrueQ[checks[spec[[1]]]["passed"]],r=toolProcess[If[name==="JuliaPackages",juliaCommand[config,spec[[2]]],Prepend[spec[[2]],config[spec[[1]]]]]];
    ok=AssociationQ[r]&&r["ExitCode"]===0&&(spec[[3]]===None||StringContainsQ[r["StandardOutput"],spec[[3]]]);
    If[name==="JuliaPackages"&&TrueQ[ok],
     output=r["StandardOutput"];
     dependencies=StringCases[output,"FEAMMATCH2_JULIA_DEP="~~p:Except["\n"|"\r"]..:>p];
     AssociateTo[config,<|"FeAmGenSourceDirectory"->probeLine[output,"FEAMMATCH2_FEAMGEN_ROOT="],
       "JuliaVersion"->probeLine[output,"FM2_JULIA_VERSION="],"FeAmGenVersion"->probeLine[output,"FM2_FEAMGEN_VERSION="],
       "JuliaDependencySources"->dependencies|>]];
    AssociateTo[checks,name-><|"passed"->TrueQ[ok],"status"->If[TrueQ[ok],"passed","failed"],"message"->If[AssociationQ[r],r["StandardOutput"]<>r["StandardError"],"process failed or timed out"]|>],
    AssociateTo[checks,name-><|"passed"->False,"status"->"not_run","message"->"executable unavailable"|>]]],commands];
  If[TrueQ[checks["PythonExecutable"]["passed"]],
   r=toolProcess[{config["PythonExecutable"],"-c","import ast,json,hashlib,fractions,subprocess,pathlib,sys; assert sys.version_info >= (3,9); print(sys.version)"}];
   ok=AssociationQ[r]&&r["ExitCode"]===0;version=If[AssociationQ[r],r["StandardOutput"]<>r["StandardError"],"Python probe failed"];
   If[ok,directory=CreateDirectory[];capability=runPythonHelper["capabilities",<||>,{},directory,"capabilities",config];
    ok=!FailureQ[capability];If[ok,AssociateTo[config,"PythonIdentity"-><|"version"->version,"capabilities"->capability["statistics"]|>]];
    DeleteDirectory[directory,DeleteContents->True]];
   AssociateTo[checks,"PythonCapabilities"-><|"passed"->TrueQ[ok],"status"->If[TrueQ[ok],"passed","failed"],"message"->version|>],
   AssociateTo[checks,"PythonCapabilities"-><|"passed"->False,"status"->"not_run","message"->"Python unavailable; other checks still completed"|>]]];
 If[mode==="full"&&probe&&And@@Lookup[Values[checks],"passed"],
  fingerprint=If[AssociationQ[reused],OptionValue["PreviousCheck"]["probe_fingerprint"],toolchainProbeFingerprint[config]]];
 path=Lookup[config,"FeynRulesDirectory",None];
 If[StringQ[path],AssociateTo[config,"FeynRulesVersion"->readPackageVersion[FileNameJoin[{path,"FeynRulesPackage.m"}],"FR$VersionNumber"]]];
 path=Lookup[config,"ABC4EFTDirectory",None];
 If[StringQ[path],AssociateTo[config,"ABC4EFTVersion"->readPackageVersion[FileNameJoin[{path,"Kernel","init.m"}],"$ABC4EFTVersion"]]];
 report=<|"schema"->"feammatch2.toolchain-check.v2","implementation"->"native_Wolfram","passed"->And@@Lookup[Values[checks],"passed"],
 "mode"->mode,"runtime_probes_requested"->probe,"runtime_probes_reused"->AssociationQ[reused],
 "probe_fingerprint"->If[StringQ[fingerprint],fingerprint,Null],"config"->config,"checks"->checks|>;
 If[!TrueQ[report["passed"]],Failure["MissingDependencies",<|"MessageTemplate"->"Dependency checks failed; Report contains every completed check.","Report"->report|>],report]
];
