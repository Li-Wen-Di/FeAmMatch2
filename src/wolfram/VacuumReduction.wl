(* Exact-D dispatch. No generic four-dimensional master substitution occurs here. *)
ClearAll[prepareTadpoleReduction];
prepareTadpoleReduction[n_Integer,mass_,config_]:=Module[{header,rules,back,source,symbols,nmax},
 If[n<=0||TrueQ[PossibleZeroQ[mass]],Return[<|"Expression"->0,"Stage"->"scaleless_vacuum"|>]];
 If[n===1,Return[<|"Expression"->VacuumIntegral[1,mass],"Stage"->"tadpole_master"|>]];
 header=Lookup[DefaultToolchain[config],"SunsetHeader",Missing[]];
 If[!StringQ[header]||!FileExistsQ[header],Return[fail["SunsetHeader","Bundled sunset header is missing, or SunsetHeader override is invalid."]]];
 symbols=DeleteDuplicates[Cases[{mass},_Symbol,Infinity]];
 rules=MapIndexed[#1->Symbol["fmMass"<>ToString[First[#2]]]&,symbols];
 back=rules/.Rule[x_,y_]:>Rule[Symbol["FeAmMatch2`FORM`"<>SymbolName[y]],x];
 nmax=Max[2,n];
 source="#include sunset-proc.h\n#define N \""<>ToString[nmax]<>"\"\nCF F;\nSymbols a1,a2,a3,m1,m2,m3,D"<>
   If[symbols=!={},","<>StringRiffle[formText/@(symbols/.rules),","],""]<>";\nOff Statistics;\nL Result=F("<>ToString[n]<>","<>formText[mass/.rules]<> ");\n#call OneLoopRecursion\nid F(0,m1?)=0;\n.sort\nFormat Mathematica;\n#write <result.out> \"%E\",Result\n.end\n";
 <|"Source"->source,"Config"->Join[config,<|"Assets"-><|"sunset-proc.h"->header|>|>],"BackRules"->back|>
];

finishVacuumReduction[prepared_,job_]:=Module[{expr},
 If[FailureQ[job],Return[job]];
 expr=readExpression[FileNameJoin[{job["directory"],"result.out"}]];
 If[FailureQ[expr],Return[expr]];
 expr=expr/.prepared["BackRules"];
 If[!KeyExistsQ[prepared,"Recurrence"],Return[<|"Expression"->expr,"Stage"->"exact_D_tadpole_reduced","Job"->job|>]];
 If[!FreeQ[expr,VacuumIntegral[x_Integer,y_Integer,z_Integer,___]/;{x,y,z}!={1,1,1}],
  Return[fail["UnreducedIntegral","A non-master sunset remained after reduction."]]];
 <|"Expression"->expr,"Stage"->"exact_D_vacuum_reduced","Recurrence"->prepared["Recurrence"],
   "Job"->job,"PhysicalCoefficients"->Null|>
];

runVacuumReduction[prepared_]:=If[AssociationQ[prepared]&&KeyExistsQ[prepared,"Source"],
 finishVacuumReduction[prepared,RunFORMTask[prepared["Source"],prepared["Config"]]],prepared];
reduceTadpoleFORM[n_Integer,mass_,config_]:=runVacuumReduction[prepareTadpoleReduction[n,mass,config]];

prepareIndependentReduction[vi_VacuumIntegral,config_]:=Module[{args=List@@vi,idx},
 Which[
  Length[args]===2&&IntegerQ[args[[1]]],prepareTadpoleReduction[args[[1]],args[[2]],config],
  Length[args]===6,idx=Take[args,3];If[AllTrue[idx,IntegerQ]&&Min[idx]>=0&&Count[idx,0]<2,
    prepareSunsetReduction[idx,Drop[args,3],config],None],
  True,None]
];

ReduceVacuumIntegrals[expression_,config_Association]:=Module[
 {reduce,reduceAll,cache=<||>,preparedResults=<||>,jobs={},ints,replacements,result,workers=Lookup[config,"FORMWorkers",1]},
 reduce[vi_VacuumIntegral]:=Module[{args=List@@vi,idx,masses,j,other,polynomial,tensor,family,r,key,q=Unique["boundaryQ"],s=Unique["boundaryR"]},
  key=ToString[vi,InputForm];If[KeyExistsQ[cache,key],Return[cache[key]]];
  If[KeyExistsQ[preparedResults,key],r=preparedResults[key],
   If[Length[args]===2,
   If[!IntegerQ[args[[1]]],Return[fail["IntegralIndex","Integer integral index required."]]];
   r=reduceTadpoleFORM[args[[1]],args[[2]],config],
   If[Length[args]=!=6,Return[fail["IntegralArity","Expected two or six integral arguments."]]];
   idx=Take[args,3];masses=Drop[args,3];
   If[!AllTrue[idx,IntegerQ],Return[fail["IntegralIndex","Integer integral indices required."]]];
   If[Count[idx,x_/;x<=0]>=2,r=<|"Expression"->0|>,
    If[Min[idx]<0,
     j=First[FirstPosition[idx,x_/;x<0]];other=Delete[Range[3],j];
     polynomial=(SP[q,q]+SP[s,s]-2 SP[q,s]-masses[[j]]^2)^(-idx[[j]]);
     (* A missing line makes the two remaining integrations independent. OPITeR
        reduces one loop with the second momentum as its external projector. *)
     tensor=ReduceHardTensor[polynomial*VacuumDenominator[1,masses[[other[[1]]]],idx[[other[[1]]]]]*
        VacuumDenominator[2,masses[[other[[2]]]],idx[[other[[2]]]]],{q},{s},config];
     If[FailureQ[tensor],Return[tensor]];
     If[KeyExistsQ[tensor,"Jobs"],jobs=Join[jobs,tensor["Jobs"]],AppendTo[jobs,tensor["Job"]]];
     family=NormalizeVacuumFamilies[tensor["Expression"],{q,s},{},config];
     If[FailureQ[family],Return[family]];AppendTo[jobs,family["Job"]];
     replacements=reduceAll[DeleteDuplicates[Cases[family["Expression"],_VacuumIntegral,{0,Infinity}]]];
     If[FailureQ[replacements],Return[replacements]];
     If[AnyTrue[Last/@replacements,FailureQ],Return[SelectFirst[Last/@replacements,FailureQ]]];
     r=<|"Expression"->(family["Expression"]/.replacements)|>,
     r=ReduceSunset[idx,masses,config]]]]];
  If[FailureQ[r],Return[r]];
  If[KeyExistsQ[r,"Job"],AppendTo[jobs,r["Job"]]];
  AssociateTo[cache,ToString[vi,InputForm]->r["Expression"]];r["Expression"]
 ];
 reduceAll[list_List]:=Module[{new,prepared,ready,responses,id},
  If[workers>1,
   new=Select[list,Function[item,id=ToString[item,InputForm];!KeyExistsQ[cache,id]&&!KeyExistsQ[preparedResults,id]]];
   prepared=Map[prepareIndependentReduction[#,config]&,new];
   If[AnyTrue[prepared,FailureQ],Return[SelectFirst[prepared,FailureQ]]];
   ready=Flatten@Position[Map[AssociationQ[#]&&KeyExistsQ[#,"Source"]&,prepared],True,{1}];
   responses=runFORMBatch[({#["Source"],#["Config"]}& /@ prepared[[ready]]),workers];
   If[FailureQ[responses],Return[responses]];
   Do[AssociateTo[preparedResults,ToString[new[[j]],InputForm]->If[MemberQ[ready,j],
      finishVacuumReduction[prepared[[j]],responses[[First[FirstPosition[ready,j]]]]],prepared[[j]]]],
    {j,Flatten@Position[AssociationQ /@ prepared,True,{1}]}]];
  (#->reduce[#]& /@ list)
 ];
 ints=DeleteDuplicates[Cases[expression,_VacuumIntegral,{0,Infinity}]];
 replacements=reduceAll[ints];If[FailureQ[replacements],Return[replacements]];
 If[AnyTrue[Last/@replacements,FailureQ],Return[SelectFirst[Last/@replacements,FailureQ]]];
 result=(expression/.replacements)/.VacuumIntegral[1,1,1,x_,y_,z_]:>Apply[VacuumIntegral,Join[{1,1,1},Sort[{x,y,z}]]];
 <|"Expression"->result,"Stage"->"exact_D_vacuum_reduced","Jobs"->jobs,"PhysicalCoefficients"->Null|>
];

(* Permute the index and mass of each line together before dispatching IBP.
   If a line is absent, a massless remaining tadpole is scaleless even
   with polynomial numerators from a negative index on the absent line. *)
canonicalVacuum[vi:VacuumIntegral[a_Integer,b_Integer,c_Integer,x_,y_,z_]]:=Module[
 {lines={{a,x},{b,y},{c,z}}},
 If[AnyTrue[{x,y,z},NumericQ[#]&&(!TrueQ[Im[#]==0]||TrueQ[#<0])&],Return[vi]];
 If[Min[a,b,c]<=0&&AnyTrue[lines,First[#]>0&&Last[#]===0&],Return[0]];
 If[Min[a,b,c]<0,Return[vi]];
 VacuumIntegral@@Flatten[Transpose[SortBy[lines,{Last,First}]]]
];
canonicalVacuum[vi_]:=vi;

EvaluateHardAmplitude[expression_,loops_List,external_List,heavy_List,light_List,order_Integer,config_Association]:=Module[
 {hard,fractions,tensor,family,reduced},
 hard=timedStage["FORMHardExpansion",HardExpand[expression,loops,external,heavy,light,order,config]];If[FailureQ[hard],Return[hard]];
 If[loops==={},Return[hard]];
 fractions=timedStage["FORMPartialFractions",partialFractionVacuum[hard["Expression"],loops,external,config]];If[FailureQ[fractions],Return[fractions]];
 tensor=timedStage["FORMTensorReduction",ReduceHardTensor[fractions["Expression"],loops,external,config]];If[FailureQ[tensor],Return[tensor]];
 family=timedStage["FORMFamilyNormalization",normalizeSingleMassFamilies[tensor["Expression"],loops,external,config]];If[FailureQ[family],Return[family]];
 reduced=timedStage["FORMIntegralReduction",ReduceVacuumIntegrals[
   If[Length[loops]===2,family["Expression"]/.vi_VacuumIntegral:>canonicalVacuum[vi],family["Expression"]],config]];
 If[FailureQ[reduced],Return[reduced]];
 Join[reduced,<|"Stages"-><|"Hard"->hard,"PartialFractions"->fractions,"Tensor"->tensor,"Family"->family|>|>]
];
