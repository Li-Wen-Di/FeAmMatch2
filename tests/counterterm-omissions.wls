(* Run after example1 with FM2_KEEP_WORK=1. Only read trusted local artifacts.
   Replay the EFT quadratic insertion against the same generated diagrams,
   tagging each tree-level dimension-six and dimension-eight coefficient. *)
$HistoryLength=0;
root=DirectoryName[$InputFileName,2];
Get[FileNameJoin[{root,"src","wolfram","FeAmMatch2.wl"}]];
Begin["FeAmMatch2`Private`"];
requireTest[name_,test_]:=(Print[name,"  ",TrueQ[test]];If[!TrueQ[test],Exit[1]]);
example=FileNameJoin[{Global`root,"example","example1"}];
out=Replace[Environment["FM2_OUTPUT"],Except[_String]:>FileNameJoin[{example,"output"}]];
report=Import[FileNameJoin[{out,"run-report.json"}],"RawJSON"];
work=report["WorkDirectory"];
input=FileNameJoin[{example,"input"}];
task=CreateMatchingTask[input<>"/UV.fr",input<>"/EFTGreen.fr",Import[input<>"/request.json","RawJSON"]];
requireTest["retained example1",report["Status"]==="complete"&&task["Identity"]===report["TaskIdentity"]&&
 StringQ[work]&&FileExistsQ[work<>"/loop-evidence.wl"]];
two=Get[work<>"/loop-evidence.wl"];
one=two["OneLoop"];aux=one["AuxiliaryBasis"];eft=task["EFT"];aug=aux["Theory"];
dir=work<>"/loops/two";
hard=Get[dir<>"/uv-hard-action.wl"];
inserts=Get[dir<>"/uv-insertions.wl"];
response=one["LocalPoleData"];directions=response["PoleDirections"];
eps=modelSymbol["eps"];
cut[ch_,x_]:=matchingWeightTruncate[x,task,Most[ch["Momenta"]],Length[ch["ExternalFields"]],0,ch["Process"]["momentum_order"]];
assemble[fn_]:=Association@KeyValueMap[Function[{key,c},
 key->Join[c,<|"Expression"->Expand[c["Expression"]+cut[c,fn[key]]]|>]],hard];
direction[key_]:=response["DirectionChannels"][key]["Expression"]/.two["DirectionRules"];
baseline=assemble[direction];
verifyPoles[ct_]:=checkPoleConsistency[task,one,ct,eps];
baselineAudit=auditTwoLoopChannels[eft,baseline,eps,verifyPoles];
requireTest["unmodified Laurent replay",AssociationQ[baselineAudit]&&
 AllTrue[Expand[baselineAudit["Projection"]["Values"]-two["Projection"]["Values"]],#===0&]];
requireTest["full model pole equations",Lookup[baselineAudit["Checks"],{"DoublePoleEquation","PhysicalSinglePoleRGE"}]==={"passed","passed"}];

(* A momentum-local pole is removable even when its coefficient is wrong.
   Inject a shift proportional to the actual six-field tree coupling. *)
six=Last[eft["WilsonCoefficients"]];
probeAction=(six/.one["Tree"]["Rules"]) D[eft["Lagrangian"],six];
requireTest["nonzero six-field probe",Expand[probeAction]=!=0];
probeChannels=actionTheoryChannels[eft,probeAction,baseline];
shiftPole[n_]:=Association@KeyValueMap[Function[{key,ch},key->Join[ch,
 <|"Expression"->ch["Expression"]+probeChannels[key]["Expression"]/eps^n|>]],baseline];
requireTest["local double pole evades subtraction alone",AssociationQ[auditTwoLoopChannels[eft,shiftPole[2],eps]]];
requireTest["full model rejects incorrect double residue",MatchQ[auditTwoLoopChannels[eft,shiftPole[2],eps,verifyPoles],Failure["DoublePoleMismatch",_]]];
requireTest["full model rejects incorrect single residue",MatchQ[auditTwoLoopChannels[eft,shiftPole[1],eps,verifyPoles],Failure["PhysicalSinglePoleMismatch",_]]];

(* Only the quadratic insertion of the mass shift promotes these tree
   contributions. Keep the dimension weights through the integrand cut. *)
markerAction=Total[(Last[#] D[eft["Lagrangian"],First[#]])&/@directions];
prepared=PrepareInsertionTheory[aug,markerAction];
weights=Association[Table[c->Max[0,-aug["Parameters"][c]["Dimension"]],{c,aug["WilsonCoefficients"]}]];
tagged=Map[Function[r,First[r]->Last[r] Switch[weights[First[r]],4,tag8,2,tag6,_,1]],aux["Tree"]["Rules"]];
massRules=Table[f["Mass"]->SelectFirst[task["UV"]["Fields"],#["Symbol"]===(f["Symbol"]/.task["LightFieldMap"])&]["Mass"],{f,aug["Fields"]}];
aliases=<|"Aliases"->Get[dir<>"/one-loop/eft-poles/direction/models/aliases.wl"]|>;
tmp=CreateDirectory[];
cfg=Join[report["Toolchain"]["config"],<|"ExtractUVPoles"->True,"EpsilonOrder"->-1,"WorkingDirectory"->tmp,
 "InsertionSymbol"->prepared["Marker"],"CoefficientRules"->Join[tagged,massRules,prepared["CoefficientRules"]],
 "CouplingWeights"->Join[weights,Association[(#["Coefficient"]->Max[0,#["Dimension"]-4])&/@prepared["Vertices"]]],
 "MaxCouplingWeight"->4,"RetainAssetCopies"->False|>];
quad=Select[response["GraphRecords"],Lookup[#,"Insertion",None]==="external-zero-momentum-quadratic-source"&];
requireTest["quadratic graphs present",Length[quad]>0];
replayRecord[r_]:=Module[{n=Length[r["Channel"]],proc,replay,old},
 proc=<|"loops"->1,"legs"->n+1,"PhysicalExternalCount"->n,"momentum_order"->6-n,"taylor_order"->6-n|>;
 replay=IntegrateTheoryTask[prepared["Theory"],aliases,r,proc,cfg];
 If[FailureQ[replay],Print[replay];Exit[1]];
 old=Get[r["Directory"]<>"/independent-quadratic-hard.wl"];
 requireTest["remove tags reproduces "<>FileNameTake[r["Directory"]],
  Expand[(replay["LaurentExpression"]/.{tag6->1,tag8->1})-old["LaurentExpression"]]===0];
 theoryPolePart[replay["LaurentExpression"],eps,1]/.two["DirectionRules"]
];
taggedChannels=GroupBy[quad,theoryChannelKey[#["Channel"]]&->replayRecord,Total];
DeleteDirectory[tmp,DeleteContents->True];
checkOmission[tag_,power_,label_]:=Module[{omitted},
 omitted=assemble[Function[k,direction[k]-Coefficient[Lookup[taggedChannels,k,0],tag,power]]];
 requireTest[label,MatchQ[auditTwoLoopChannels[eft,omitted,eps],Failure["NonlocalHardCounterterm",_]]]
];
checkOmission[tag8,1,"single dimension eight omitted"];
checkOmission[tag6,2,"double dimension six omitted"];

(* Suppressing O(eps) should change a finite coefficient even with clean poles. *)
shortRules=Map[First[#]->Coefficient[Last[#],eps,0]&,two["DirectionRules"]];
short=assemble[Function[k,response["DirectionChannels"][k]["Expression"]/.shortRules]];
shortAudit=auditTwoLoopChannels[eft,short,eps,verifyPoles];
requireTest["omitting O(eps) changes finite matching",AssociationQ[shortAudit]&&
 AnyTrue[Expand[shortAudit["Projection"]["Values"]-baselineAudit["Projection"]["Values"]],#=!=0&]];
sources=Select[inserts["Records"],Lookup[#,"Insertion",None]==="zero-momentum-heavy-source"&&KeyExistsQ[#,"Directory"]&];
requireTest["heavy source graphs present",Length[sources]>0];
tadpole=GroupBy[sources,theoryChannelKey[#["Channel"]]&->(Get[#["Directory"]<>"/independent-source-hard.wl"]["LaurentExpression"]&),Total];
noTadpole=assemble[Function[k,direction[k]-Lookup[tadpole,k,0]]];
requireTest["heavy tadpole insertion omitted",MatchQ[auditTwoLoopChannels[eft,noTadpole,eps],Failure["NonlocalHardCounterterm",_]]];
End[];
Exit[0];
