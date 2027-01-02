(* Use the two shipped outputs by default, or fresh runs via FM2_RESULT_1/2. *)
$HistoryLength=0;
root=DirectoryName[$InputFileName,2];
Get[root<>"/src/wolfram/FeAmMatch2.wl"];
test[label_,ok_]:=(Print[label,"  ",TrueQ[ok]];If[!TrueQ[ok],Exit[1]]);
Do[
 base=root<>"/example/example"<>ToString[i];
 out=Replace[Environment["FM2_RESULT_"<>ToString[i]],Except[_String]:>base<>"/output"];
 green[i]=Get[out<>"/green/coefficients.wl"];
 map[i]=Get[out<>"/physical/coefficient-map.wl"];
 physical=Get[out<>"/physical/coefficients.wl"];
 task=CreateMatchingTask[base<>"/input/UV.fr",base<>"/input/EFTGreen.fr",Import[base<>"/input/request.json","RawJSON"]];
 test["metadata "<>ToString[i],AssociationQ[map[i]]&&map[i]["TaskIdentity"]===task["Identity"]&&
  map[i]["GreenBasisIdentity"]===task["EFT"]["Identity"]&&map[i]["Tadpole"]===task["Request"]["Tadpole"]];
 If[FileExistsQ[out<>"/run-report.json"],
  report=Import[out<>"/run-report.json","RawJSON"];
  test["report digests "<>ToString[i],report["Status"]==="complete"&&report["TaskIdentity"]===map[i]["TaskIdentity"]&&
    report["Matching"]["GreenDigest"]===map[i]["GreenDigest"]&&report["Matching"]["MapDigest"]===map[i]["MapDigest"]]];
 replay=ReconstructPhysicalCoefficients[map[i],Reverse[green[i]],task["Identity"]];
 test["disk replay "<>ToString[i],ListQ[replay]&&First/@replay===First/@physical&&
  AllTrue[Expand[(Last/@replay)-(Last/@physical)],#===0&]];
 test["legacy map rejected",FailureQ[ReconstructPhysicalCoefficients[Join[map[i],
   <|"Schema"->"feammatch2.physical-coefficient-map.v2"|>],green[i]]]];
 ,{i,2}];
test["same Green names",First/@green[1]===First/@green[2]];
Do[
 test["reject exchanged Green rules "<>ToString[i],
  MatchQ[ReconstructPhysicalCoefficients[map[i],green[3-i]],Failure["CoefficientMapGreen",_]]];
 test["reject wrong task "<>ToString[i],
  MatchQ[ReconstructPhysicalCoefficients[map[i],green[i],map[3-i]["TaskIdentity"]],Failure["CoefficientMapTask",_]]];
 ,{i,2}];
test["reject modified coefficient",MatchQ[ReconstructPhysicalCoefficients[map[1],
 ReplacePart[green[1],{1,2}->(Last[First[green[1]]]+1)]],Failure["CoefficientMapGreen",_]]];
Do[
 altered=Join[map[1],<|key->map[2][key]|>];
 test["reject modified "<>key,MatchQ[ReconstructPhysicalCoefficients[altered,green[1]],Failure["CoefficientMapIntegrity",_]]];
 ,{key,{"TaskIdentity","Tadpole","ParameterWeights","GreenPrecisionCorrections","Rules"}}];
Exit[0];
