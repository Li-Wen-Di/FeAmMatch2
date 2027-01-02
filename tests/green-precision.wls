(* Run with the shipped examples, or supply fresh results and optional
   retained loop-evidence.wl files for a direct pre-truncation comparison. *)
$HistoryLength=0;
root=DirectoryName[$InputFileName,2];
Get[root<>"/src/wolfram/FeAmMatch2.wl"];
test[label_,ok_]:=(Print[label,"  ",TrueQ[ok]];If[!TrueQ[ok],Exit[1]]);
zero[x_]:=Together[Expand[x]]===0;
(* At one loop, the physical mass receives the mass, kinetic and
   four-derivative two-point terms. Use no conversion map in this check. *)
massShift[rules_]:=Coefficient[Expand[(mG2-mL^2 ZG+mL^4 CBoxG)/.rules],h,1];
clean[expr_]:=expr/.s_Symbol/;StringStartsQ[Context[s],{"FeAmMatch2`Input","FeAmMatch2`Model`"}]:>Symbol["Global`"<>SymbolName[s]];
Do[
 label=ToString[i];
 out=Replace[Environment["FM2_RESULT_"<>label],Except[_String]:>root<>"/example/example"<>label<>"/output"];
 green[i]=Get[out<>"/green/coefficients.wl"];
 map[i]=Get[out<>"/physical/coefficient-map.wl"];
 full[i]=GreenRulesForConversion[map[i],green[i],map[i]["TaskIdentity"]];
 test["six finite Green inputs "<>label,ListQ[full[i]]&&Length[full[i]]===6&&First/@full[i]===First/@green[i]];
 test["input order independent "<>label,GreenRulesForConversion[map[i],Reverse[green[i]]]===full[i]];
 test["wrong task "<>label,MatchQ[GreenRulesForConversion[map[i],green[i],"wrong"],Failure["CoefficientMapTask",_]]];
 test["altered precision reserve "<>label,MatchQ[GreenRulesForConversion[
    Join[map[i],<|"GreenPrecisionCorrections"->{}|>],green[i]],Failure["CoefficientMapIntegrity",_]]];
 test["target results unchanged "<>label,green[i]===Get[out<>"/green/coefficients.wl"]];
 test["unbound map "<>label,FailureQ[GreenRulesForConversion[KeyDrop[map[i],"GreenDigest"],green[i]]]];
 evidence=Environment["FM2_EVIDENCE_"<>label];
 If[StringQ[evidence],
  test["retained evidence "<>label,FileExistsQ[evidence]];
  data=Get[evidence];
  stages=clean[{data["OneLoop"]["Tree"]["Rules"],data["OneLoop"]["OneLoopLaurentRules"],data["TwoLoopLaurentRules"]}];
  Do[
   reference=Association[stages[[order+1]]];
   test["finite inputs "<>label<>" order "<>ToString[order],Sort[Keys[reference]]===Sort[First/@full[i]]&&
     AllTrue[full[i],zero[Coefficient[Expand[Last[#]],h,order]-Coefficient[reference[First[#]],eps,0]]&]],
   {order,0,2}]];
 ,{i,2}];
test["reject exchanged Green inputs",MatchQ[GreenRulesForConversion[map[1],green[2]],Failure["CoefficientMapGreen",_]]];
test["reject double restoration",MatchQ[GreenRulesForConversion[map[1],full[1]],Failure["CoefficientMapGreen",_]]];
test["example 1 has a nonzero precision reserve",!zero[massShift[full[1]]-massShift[green[1]]]];
test["example 1 one-loop mass reserve",zero[massShift[full[1]]-massShift[green[1]]-
 lambda1^2 mL^6 (15 Log[M^2/mu^2]-31)/(3 M^6)]];
test["example 2 needs no reserve",full[2]===green[2]];
Exit[0];
