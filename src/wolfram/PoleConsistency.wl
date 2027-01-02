(* Independent of the assembled two-loop amplitude: in d=4-2 eps the
   MS double residue is 1/2 D A1[A1] for the one-loop residue A1.
   Project both sides at final precision (the mass threshold reserve is
   for finite matching, not for the EFT pole recursion). *)
checkDoublePoles[task_,data_,counter_,eps_]:=Catch[Module[
 {eft=task["EFT"],base,dirs,expected,channels,delta},
 If[!ListQ[data["PoleDirections"]]||Sort[First/@data["PoleDirections"]]=!=Sort[eft["WilsonCoefficients"]],
  Throw[fail["PoleDirections","The double-pole test needs one direction per Green coefficient."],"FM2TheoryStage"]];
 base=ProjectTheoryAmplitudes[eft,data["Channels"]];
 If[FailureQ[base],Throw[base,"FM2TheoryStage"]];
 (* Channels are divergent diagrams, DirectionAction is a counterterm. *)
 dirs=Map[Last[#]->-Coefficient[Expand[First[#]/.base["Rules"]],eps,-1]&,data["PoleDirections"]];
 expected=Coefficient[Expand[data["DirectionAction"]/.dirs],eps,-1]/2;
 delta=Coefficient[Expand[counter["Lagrangian"]],eps,-2]-expected;
 channels=actionTheoryChannels[eft,delta,data["Channels"]];
 If[FailureQ[channels],Throw[channels,"FM2TheoryStage"]];
 Do[With[{res=Factor[matchingWeightTruncate[ch["Expression"],task,Most[ch["Momenta"]],Length[ch["ExternalFields"]]]]},
   If[res=!=0,Throw[Failure["DoublePoleMismatch",<|"MessageTemplate"->"Two-loop double pole violates the one-loop pole equation.",
     "ExternalFields"->ch["ExternalFields"],"Residual"->res|>],"FM2TheoryStage"]]],{ch,Values[channels]}];
 "passed"
],"FM2TheoryStage"];

(* Single real Z2-even scalar, d<=6. Resolve by vertices, independent of
   coefficient names, operator normalization and the production field map.
   The physical beta functions are Eq. (42) of arXiv:2311.13630.
   The simple residue at two loops is beta^(2)/4 in d=4-2 eps. *)
checkPhysicalSinglePoles[task_,tree_,counter_,eps_]:=Catch[Module[
 {eft=task["EFT"],f,mu,nu,x,z,b,q,d,c,vars,ref,template,combined,probe,coef,
  mass,quartic,sextic,physical,beta,res,dims={2,4,6},w},
 If[Length[eft["FieldSymbols"]]=!=1||task["Request"]["MaxDimension"]=!=6||
    AnyTrue[eft["Terms"],OddQ[#["FieldDegree"]]&],Return["not_applicable"]];
 f=First[eft["FieldSymbols"]];vars={x,z,b,q,d,c};
 ref=scalarActionTheory[Join[eft,<|"WilsonCoefficients"->vars|>],
   -x f^2/2+z ScalarJet[f,{mu}]^2/2-b ScalarJet[f,{mu,mu}] ScalarJet[f,{nu,nu}]/2
   -q f^4/24-d f^3 ScalarJet[f,{mu,mu}]/24-c f^6/720];
 If[FailureQ[ref],Throw[ref,"FM2TheoryStage"]];
 template=Association[Table[With[{fields=ConstantArray[f,n]},theoryChannelKey[fields]->
   <|"ExternalFields"->fields,"Momenta"->independentExternalMomenta[n]|>],{n,dims}]];
 combined=actionTheoryChannels[eft,tree+probe Coefficient[Expand[counter["Lagrangian"]],eps,-1],template];
 If[FailureQ[combined],Throw[combined,"FM2TheoryStage"]];
 coef=ProjectTheoryAmplitudes[ref,combined];If[FailureQ[coef],Throw[coef,"FM2TheoryStage"]];
 (* Linearize the EOM map in the pole insertion and in dimension-six
    operators. Keep the wave-function pole even for canonical tree fields. *)
 mass=x/z+w b x^2/z^3;
 quartic=q/z^2+w (-x d/z^3+4 b x q/z^4);
 sextic=w (c/z^3-5 q d/z^4+10 b q^2/z^5);
 physical={mass,quartic,sextic};
 beta={-5 mass quartic^2/6,-(17 quartic^3+10 mass quartic sextic)/3,-427 quartic^2 sextic/6};
 res=(D[physical/.coef["Rules"],probe]-(beta/.coef["Rules"])/4)/.probe->0;
 res=MapThread[Factor[matchingWeightTruncate[Coefficient[#,w,0]+Coefficient[#,w,1],task,{},#2]]&,{res,dims}];
 If[res=!={0,0,0},Throw[Failure["PhysicalSinglePoleMismatch",<|"MessageTemplate"->"The physical single poles disagree with the scalar two-loop beta functions.",
   "MassQuarticSexticResiduals"->res|>],"FM2TheoryStage"]];
 "passed"
],"FM2TheoryStage"];

checkPoleConsistency[task_,one_,counter_,eps_]:=Catch[Module[{double,single},
 double=checkDoublePoles[task,one["LocalPoleData"],counter,eps];
 If[FailureQ[double],Throw[double,"FM2TheoryStage"]];
 single=checkPhysicalSinglePoles[task,one["Tree"]["Lagrangian"],counter,eps];
 If[FailureQ[single],Throw[single,"FM2TheoryStage"]];
 <|"DoublePoleEquation"->double,"PhysicalSinglePoleRGE"->single,
   "IndependentOverallPoleCheck"->"partial","IndependentOffShellSinglePoleCheck"->"not_performed"|>
],"FM2TheoryStage"];
