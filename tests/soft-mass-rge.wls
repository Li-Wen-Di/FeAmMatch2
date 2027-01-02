(* Regression for the two supplied UV potentials and their respective
   tadpole prescriptions. Read the physical results, never the matching map. *)
$HistoryLength=0;
root=DirectoryName[$InputFileName,2];
Get[root<>"/src/wolfram/FeAmMatch2.wl"];
assertRG[label_,ok_]:=(Print[label,"  ",TrueQ[ok]];If[!TrueQ[ok],Exit[1]]);
exampleOut[i_]:=Replace[Environment["FM2_RESULT_"<>ToString[i]],
 Except[_String]:>root<>"/example/example"<>ToString[i]<>"/output"];
parameters={x,big,lambda0,lambda1,lambda2,kappaH,lambdaH};
potential=x phi^2/2+big heavy^2/2+lambda0 phi^4/24+lambda1 heavy phi^2/2+
 lambda2 heavy^2 phi^2/4+kappaH heavy^3/6+lambdaH heavy^4/24;
uvPoles=ScalarUVPoles[potential,{phi,heavy},ep];
origin={phi->0,heavy->0};
(* Keep the classical origin stationary for the MSbar example. The second
   example cancels the full heavy one-point function and has no tree source. *)
running[v_,model_]:=Module[{p=If[model===1,
   v-(D[v,heavy]/.origin) D[potential,heavy]/big,v/.lambda1->0]},
  {D[p,{phi,2}],D[p,{heavy,2}],D[p,{phi,4}],D[p,{phi,2},heavy],
   D[p,{phi,2},{heavy,2}],D[p,{heavy,3}],D[p,{heavy,4}]}/.origin];
runUV[expr_,beta_]:=Sum[beta[[j]] D[expr,parameters[[j]]],{j,Length[parameters]}]+
 beta[[2]] D[expr,logM]/big;
(* Project only after re-expansion. No use of physicalWeightCut here. *)
softCut[v_,model_]:=MapThread[Function[{entry,limit},
  With[{poly=Expand[entry/.{x->rho^2 x,kappaH->rho^If[model===2,1,0] kappaH}]},
   Factor[Sum[Coefficient[poly,rho,j],{j,0,limit}]]]],{v,{4,2,0}}];
zero={0,0,0};
Do[
 file=exampleOut[i]<>"/physical/coefficients.wl";
 assertRG["physical output "<>ToString[i],FileExistsQ[file]];
 raw=Get[file];
 assertRG["physical channels",First/@raw==={C1,C2,C3}];
 coeffs=Expand[(Last/@raw)/.Log[M^2/mu^2]->logM/.{mL->Sqrt[x],M->Sqrt[big]}];
 {tree,one,two}=Table[Coefficient[coeffs,h,j],{j,0,2}];
 {r,q,c}=tree;{dr,dq,dc}=one;
 b1=running[uvPoles["BetaPotentialOneLoop"],i];
 b2=running[uvPoles["BetaPotentialTwoLoop"],i];
 (* Eq. (42) of arXiv:2311.13630, including the one-loop input shift. *)
 eft1={r q,3 q^2+r c,15 q c};
 eft2={r dq+dr q-5 r q^2/6,6 q dq+dr c+r dc-(17 q^3+10 q r c)/3,
    15 (q dc+dq c)-427 q^2 c/6};
 res1=Expand[-2 D[one,logM]+runUV[tree,b1]-eft1];
 scaleTerms=Expand[runUV[one,b1]+runUV[tree,b2]-eft2];
 residual[t_]:=Expand[-2 D[t,logM]+scaleTerms];
 (* In the tadpole-free limit lambda1=0, beta_lambda1=lambda2 kappaH.
    The cross term of the heavy determinant with H_cl=-lambda1 phi^2/(2 big)
    gives d C4^(1)/d lambda1=-3 logM lambda2 kappaH/big. Differentiate
    before restricting to lambda1=0. The sextic response is beyond the cut. *)
 If[i===2,
  assertRG["induced cubic running",Expand[b1[[4]]-lambda2 kappaH]===0];
  assertRG["restricted running would miss the quartic",softCut[residual[two],i][[2]]=!=0];
  scaleTerms[[2]]-=3 b1[[4]] logM lambda2 kappaH/big];
 threshold=dr/.x->0;
 assertRG["one-loop RGE "<>ToString[i],softCut[res1,i]===zero];
 If[i===1,assertRG["fixed UV mass leaves spurious residuals",AllTrue[softCut[residual[two],i],#=!=0&]]];
 (* x = m_EFT^2 - h threshold + ... . Only the enhanced shift can
    promote terms in the one-loop residual to the requested precision. *)
 tuned[t_]:=softCut[Expand[residual[t]-threshold D[res1,x]],i];
 assertRG["soft-mass two-loop RGE "<>ToString[i],tuned[two]===zero];
 assertRG["detect a spurious two-loop logarithm",tuned[two+{0,logM,0}]==={0,-2,0}];
 ,{i,2}];
Exit[0];
