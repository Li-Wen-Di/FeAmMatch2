(* Fast offline checks. No Julia, external FORM job or reference WCs needed. *)
$HistoryLength=0;
root=DirectoryName[$InputFileName,2];
Get[FileNameJoin[{root,"src","wolfram","FeAmMatch2.wl"}]];
Begin["FeAmMatch2`Private`"];
assertCheck[name_,test_]:=(Print[name,"  ",TrueQ[test]];If[!TrueQ[test],Exit[1]]);
tmp=CreateDirectory[];
out=CreateDirectory[FileNameJoin[{tmp,"out"}]];
work=CreateDirectory[FileNameJoin[{tmp,"work"}]];
target=CreateDirectory[FileNameJoin[{tmp,"read"}]];
key=theoryIdentity["first"];
assertCheck["cache off",!restoreIntermediate["FORM",key,target]];
startIntermediateCache[out,work,"task"];
Do[
 files=cacheFiles[kind];
 Do[Export[FileNameJoin[{work,file}],"original","Text"],{file,files}];
 stageIntermediate[kind,key,work];
 assertCheck[kind<>" uncommitted",!restoreIntermediate[kind,key,target]];
 publishIntermediates[];
 assertCheck[kind<>" hit",restoreIntermediate[kind,key,target]&&
  AllTrue[files,Import[FileNameJoin[{target,#}],"Text"]==="original"&]];
 assertCheck[kind<>" changed key",!restoreIntermediate[kind,theoryIdentity["second"],target]];
 entry=FileNameJoin[{$cacheRoot,kind<>"-"<>key}];
 Export[FileNameJoin[{entry,First[files]}],"damaged","Text"];
 assertCheck[kind<>" corrupted",!restoreIntermediate[kind,key,target]];
 stageIntermediate[kind,key,work];publishIntermediates[];
 assertCheck[kind<>" repaired",restoreIntermediate[kind,key,target]];
 DeleteFile[FileNameJoin[{entry,Last[files]}]];
 assertCheck[kind<>" incomplete",!restoreIntermediate[kind,key,target]],
 {kind,{"Generation","FORM"}}];
ufo=FileNameJoin[{tmp,"test.py"}];
writeUFO[date_,body_]:=(Export[ufo,"# This file was automatically created by FeynRules 2.3.49\n# Version\n# Date: "<>date<>"\n"<>body,"Text"];ufoInputIdentity[ufo]);
assertCheck["ignore only UFO creation date",writeUFO["1","x=1"]===writeUFO["2","x=1"]&&writeUFO["2","x=1"]=!=writeUFO["2","x=2"]];
DeleteDirectory[tmp,DeleteContents->True];

input=FileNameJoin[{Global`root,"example","example1","input"}];
eft=LoadEFTModel[FileNameJoin[{input,"EFTGreen.fr"}]];
response=BuildOperatorResponses[eft];
assertCheck["fixture loaded",AssociationQ[response]];
template=Association[Table[theoryChannelKey[fields]-><|"ExternalFields"->fields,
 "Momenta"->independentExternalMomenta[Length[fields]]|>,{fields,response["Channels"]}]];
eps=modelSymbol["eps"];
op=D[eft["Lagrangian"],First[eft["WilsonCoefficients"]]];
sample[expr_]:=actionTheoryChannels[eft,op expr,template];
valid=auditTwoLoopChannels[eft,sample[2/eps^2+3/eps+5],eps];
assertCheck["local single and double pole subtraction",AssociationQ[valid]&&First[valid["Projection"]["Values"]]===5&&
 valid["Checks"]["IndependentOverallPoleCheck"]==="not_performed"];
assertCheck["triple pole rejected",MatchQ[auditTwoLoopChannels[eft,sample[eps^-3],eps],Failure["TwoLoopLaurentOrder",_]]];
assertCheck["logarithmic pole rejected",MatchQ[auditTwoLoopChannels[eft,sample[Log[testScale]/eps],eps],Failure["NonlocalHardCounterterm",_]]];
bad=transformTheoryChannels[sample[1/eps],Function[c,c["Expression"] SP[First[c["Momenta"]],First[c["Momenta"]]]^3]];
assertCheck["outside Green basis rejected",MatchQ[auditTwoLoopChannels[eft,bad,eps],Failure["LocalProjectionResidual",_]]];
End[];
Exit[0];
