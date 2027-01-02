(* Mathematica stage adapters with bundled FORM reduction assets. *)
BeginPackage["FeAmMatch2`"];
ScalarJet::usage="ScalarJet[field,{mu,...}] is an inert commuting derivative of a real scalar; repeated Lorentz labels are contracted.";
LoadUVModel::usage="LoadUVModel[file or association] loads an independent scalar UV action and its field/parameter metadata.";
LoadEFTModel::usage="LoadEFTModel[file or association] loads a user-defined EFT Green action and independent Wilson coefficients.";
CreateMatchingTask::usage="CreateMatchingTask[uv,eft,request] freezes independent theories, the light-field map, and explicit matching precision.";
ExtractScalarTerms::usage="ExtractScalarTerms[theory] derives local scalar monomials and derivative contractions from the input action.";
ScalarLocalVertex::usage="ScalarLocalVertex[theory,externalFields,momenta] differentiates the local scalar action, including all identical-field factorials.";
BuildOperatorResponses::usage="BuildOperatorResponses[eft] derives the exact off-shell response matrix from the supplied EFT action.";
CheckLinearDependence::usage="CheckLinearDependence[eft] reports exact rank, null space, and coefficient identities of the supplied basis.";
SolveExactSystem::usage="SolveExactSystem[matrix,rhs,variables] solves an exact overdetermined response system and checks every equation.";
ExportTheoryUFO::usage="ExportTheoryUFO[theory,directory,config] exports an independent scalar action with FeynRules and validates all scalar momentum structures.";
GenerateTheoryTask::usage="GenerateTheoryTask[theory,export,task,vertexOrder,directory,config] generates a data-driven off-shell process with FeAmGen/QGRAF.";
TotalScalarDerivative::usage="TotalScalarDerivative[localExpression,index,fields] differentiates a scalar jet polynomial by the product rule.";
SubstituteScalarFields::usage="SubstituteScalarFields[action,fieldRules,fields,dimension:Infinity] applies a local field redefinition to the entire scalar action. An integer dimension projects polynomial products during substitution.";
MatchTheoryTree::usage="MatchTheoryTree[task] eliminates canonical massive scalar fields and solves the supplied Green responses without a process-specific projection.";
DeriveBasisConversion::usage="DeriveBasisConversion[green,physical,request] builds the scalar local-field-redefinition problem; it does not read user reduction rules.";
ApplyBasisConversion::usage="ApplyBasisConversion[conversion,coefficientRules] solves the weighted full-action field transformation and returns the physical action and coefficients.";
GreenRulesForConversion::usage="GreenRulesForConversion[map,greenRules,expectedTask:Automatic] verifies the v3 map and target-order Green rules and returns the finite Green rules at the precision used for basis conversion.";
ReconstructPhysicalCoefficients::usage="ReconstructPhysicalCoefficients[map,greenRules,expectedTask:Automatic] verifies a v3 map, the supplied Green rules and optionally the task identity before conversion.";
CanonicalizeFields::usage="CanonicalizeFields[theory,action,h,loops] derives the kinetic matrix and its inverse square root through the requested loop order.";
ResolvePhysicalBasis::usage="ResolvePhysicalBasis[eft,request,directory,config] resolves an explicit physical action or runs ABC4EFT in an isolated kernel for real scalar singlets.";
IntegrateTheoryTask::usage="IntegrateTheoryTask[theory,export,generation,task,config] integrates actual off-shell scalar amplitudes with all independent external momenta preserved.";
ComputeTheoryAmplitudes::usage="ComputeTheoryAmplitudes[task,loop,directory,config] generates and integrates response-driven UV all-hard channels.";
ProjectTheoryAmplitudes::usage="ProjectTheoryAmplitudes[eft,channelResults,knownAction] solves the full exact local response system and rejects unsupported residual structures.";
MatchTheoryOneLoop::usage="MatchTheoryOneLoop[task,directory,config] computes UV hard matching and scalar Hessian local pole directions.";
BuildAuxiliaryGreenBasis::usage="BuildAuxiliaryGreenBasis[task,dimension] derives an independent auxiliary local tree basis needed for higher precision; original user coefficients remain identified separately.";
PrepareInsertionTheory::usage="PrepareInsertionTheory[theory,localCorrection] constructs marked perturbative scalar vertices, including tadpoles and quadratic vertices, from a local action.";
MatchTheoryTwoLoop::usage="MatchTheoryTwoLoop[task,directory,config] assembles UV double-hard, counterterm insertions and local pole directions.";
FieldDescriptor::usage="FieldDescriptor[association] validates extensible field metadata; it does not enable non-scalar execution.";
RunFORMTask::usage="RunFORMTask[source,config] runs one FORM task in an isolated directory, returning logs, status and provenance.";
ReduceSunset::usage="ReduceSunset[indices,masses,config] invokes the existing exact-D FORM sunset recurrences and closes tadpole boundaries.";
ReduceVacuumTensor::usage="ReduceVacuumTensor[polynomial,loops,external,config] invokes OPITeR for vacuum tensor reduction; numerator uses SP[a,b].";
VacuumIntegral::usage="VacuumIntegral[a,b,c,m1,m2,m3] or VacuumIntegral[a,m] denotes a reduced scalar integral, not its Laurent value.";
SP::usage="SP[a,b] is a symmetric scalar product in stage interchange data.";
Den::usage="Den[momentum,mass,0] denotes one scalar propagator 1/(momentum^2-mass^2+i0).";
VacuumDenominator::usage="VacuumDenominator[route,mass,power] retains a vacuum propagator; routes 1,2,3 are q1,q2,q1+q2.";
HardExpand::usage="HardExpand[expression,loops,external,heavy,light,order,config] executes the all-hard Taylor expansion in FORM.";
ReduceHardTensor::usage="ReduceHardTensor[expression,loops,external,config] applies OPITeR to a hard amplitude while preserving its vacuum denominators.";
NormalizeVacuumFamilies::usage="NormalizeVacuumFamilies[expression,loops,external,config] executes mixed-mass partial fractions, numerator cancellation and vacuum family mapping in FORM.";
PlanLaurentPrecision::usage="PlanLaurentPrecision[expression,integralDefinitions,epsilon,targetOrder] derives factor-wise Laurent requests, including poles in exact reduction coefficients and other factors.";
ReduceVacuumIntegrals::usage="ReduceVacuumIntegrals[expression,config] reduces sunset, tadpole and negative-index boundary sectors in exact D using FORM and OPITeR.";
ScalarUVPoles::usage="ScalarUVPoles[potential,fields,epsilon] returns MSbar one/two-loop action counterterms for a nonderivative renormalizable real-scalar potential; finite tadpole changes remain separate.";
EvaluateHardAmplitude::usage="EvaluateHardAmplitude[expression,loops,external,heavy,light,order,config] chains FORM hard expansion, OPITeR tensors, FORM family normalization and exact-D IBP.";
LaurentVacuum::usage="LaurentVacuum[expression,epsilon,scale,order,config] checks exact-D integral precision and executes the common MSbar Laurent combination in FORM.";
Clausen2::usage="Clausen2[theta] denotes Im[PolyLog[2,Exp[I theta]]] for real theta.";
ParseScalarExpression::usage="ParseScalarExpression[string] parses a restricted arithmetic and Den/SP language without evaluating external source code.";
ImportScalarAmplitude::usage="ImportScalarAmplitude[record] constructs an exact scalar FeAmGen integrand from lossless JSON metadata.";
PlanMatching::usage="PlanMatching[task] derives scalar process and vertex-order tasks, retaining the conservative dimension-six dependency closure.";
RunMatching::usage="RunMatching[task,directory,config] runs the independent UV/Green action workflow and exports both Green and physical results.";
DefaultToolchain::usage="DefaultToolchain[config] supplies relocatable bundled OPITeR and sunset paths; explicit overrides take priority.";
CheckToolchain::usage="CheckToolchain[config] resolves tool paths and checks external dependencies before generation. Options: Mode -> full/plan, Probe -> True/False.";
Begin["`Private`"];
$packageFile=$InputFileName;
$loadedWolframSources=Association[Table[FileNameTake[f]->IntegerString[FileHash[f,"SHA256"],16,64],{f,Sort[FileNames["*.wl",DirectoryName[$packageFile]]]}]];

DefaultToolchain[config_Association:<||>]:=Join[<|
 "OPITeRDirectory"->FileNameJoin[{DirectoryName[$packageFile,3],"packages","opiter","opiter"}],
 "SunsetHeader"->FileNameJoin[{DirectoryName[$packageFile,3],"packages","sunsetIBP.h"}]|>,config];
ClearAll[fail, formText, readExpression];
fail[tag_,message_]:=Failure[tag,<|"MessageTemplate"->message|>];

FieldDescriptor[data_Association]:=Module[{spin,name,role},
 name=Lookup[data,"name",""];role=Lookup[data,"role",""];
 spin=Lookup[data,"spin","0"];
 If[!StringQ[name]||!StringMatchQ[name,RegularExpression["[A-Za-z][A-Za-z0-9]*"]],Return[fail["FieldName","Use an ASCII field identifier."]]];
 If[!MemberQ[{"heavy","light"},role],Return[fail["FieldRole","Declare a heavy or light field."]]];
 If[!MemberQ[{0,1/2,1,"0","1/2","1"},spin],Return[fail["Spin","Metadata supports spin 0, 1/2 or 1."]]];
 Join[<|"spin"->"0","statistics"->"commuting","self_conjugate"->True,
        "index_spaces"->{},"representations"-><||>|>,
      If[MemberQ[{1/2,"1/2"},spin],<|"statistics"->"anticommuting"|>,<||>],data]
];

formText[x_Integer]:=ToString[x,InputForm];
formText[x_Rational]:="("<>ToString[Numerator[x]]<>"/"<>ToString[Denominator[x]]<>")";
formText[x_Complex]:="("<>formText[Re[x]]<>"+fmImag*"<>formText[Im[x]]<>")";
formText[x_Symbol]:=SymbolName[x];
formText[x_Plus]:="("<>StringRiffle[formText/@(List@@x),"+"]<>")";
formText[x_Times]:="("<>StringRiffle[formText/@(List@@x),"*"]<>")";
formText[Power[x_,n_Integer]]:="("<>formText[x]<>")^("<>ToString[n]<>")";
formText[SP[a_,b_]]:="("<>formText[a]<>"."<>formText[b]<>")";
formText[VacuumDenominator[r_,m_,n_]]:="fmVD("<>StringRiffle[formText/@{r,m,n},","]<>")";
formText[x_VacuumIntegral]:="F("<>StringRiffle[formText/@(List@@x),","]<>")";
formText[_]:=$Failed;
expandTerms[expr_]:=Module[{expanded=Expand[expr]},If[Head[expanded]===Plus,List@@expanded,{expanded}]];

readExpression[path_]:=Module[{text,held},
 If[!FileExistsQ[path],Return[fail["Output","FORM did not write the declared output."]]];
 text=StringReplace[Import[path,"Text"],{"\n"->"","\r"->"",";"->""}];
 held=Block[{$Context="FeAmMatch2`FORM`",$ContextPath={"System`"}},Quiet[Check[ToExpression[text,InputForm,HoldComplete],$Failed]]];
 If[held===$Failed,Return[fail["OutputSyntax","FORM expression could not be read."]]];
 (* The only evaluated input here is our own FORM-generated output. *)
 ReleaseHold[held/.{FeAmMatch2`FORM`rat[x_]:>x,FeAmMatch2`FORM`F->VacuumIntegral,
   FeAmMatch2`FORM`rat->Divide,FeAmMatch2`FORM`ddts->SP,FeAmMatch2`FORM`fmVD->VacuumDenominator,FeAmMatch2`FORM`fmImag->I,Dot->SP}]
];

prepareSunsetReduction[idx_List,masses_List,config_Association]:=Module[
 {a=idx,m=masses,perms,permutation,proc,lambda,header,symbols,rules,back,mtxt,source,nmax,cfg},
 If[Length[a]!=3||Length[m]!=3||!AllTrue[a,IntegerQ[#]&&#>=0&],Return[fail["Indices","Supply three nonnegative integer powers and three masses."]]];
 If[And@@(TrueQ[PossibleZeroQ[#]]&/@m),Return[<|"Expression"->0,"Stage"->"scaleless_vacuum","PhysicalCoefficients"->Null|>]];
 If[AnyTrue[m,NumericQ[#]&&(!TrueQ[Im[#]==0]||TrueQ[#<0])&],Return[fail["Masses","Numeric masses must be real and nonnegative."]]];
 perms=Permutations[Range[3]];proc="GeneralTwoLoopRecursion";
 permutation=SelectFirst[perms,TrueQ[PossibleZeroQ[m[[#[[1]]]]]]&&TrueQ[PossibleZeroQ[m[[#[[2]]]]-m[[#[[3]]]]]]&&!TrueQ[PossibleZeroQ[m[[#[[2]]]]]]&,Missing[]];
 If[!MissingQ[permutation],proc="OneEqZeroCollinearTwoLoopRecursion",
  lambda=Expand[m[[1]]^4+m[[2]]^4+m[[3]]^4-2(m[[1]]^2 m[[2]]^2+m[[1]]^2 m[[3]]^2+m[[2]]^2 m[[3]]^2)];
  If[TrueQ[PossibleZeroQ[lambda]],
   permutation=SelectFirst[perms,!AnyTrue[m[[#]],TrueQ[PossibleZeroQ[#]]&]&&TrueQ[PossibleZeroQ[m[[#[[3]]]]-m[[#[[1]]]]-m[[#[[2]]]]]]&,Missing[]];
   If[MissingQ[permutation],Return[fail["DegenerateMasses","Degenerate mass relation is outside the supplied recurrences."]]];
   proc="NonEqZeroCollinearTwoLoopRecursion",
   permutation={1,2,3}]];
 a=a[[permutation]];m=m[[permutation]];
 header=Lookup[DefaultToolchain[config],"SunsetHeader",Missing[]];
 If[!StringQ[header]||!FileExistsQ[header],Return[fail["SunsetHeader","Bundled sunset header is missing, or SunsetHeader override is invalid."]]];
 symbols=DeleteDuplicates[Cases[m,_Symbol,Infinity]];
 rules=MapIndexed[#1->Symbol["fmMass"<>ToString[First[#2]]]&,symbols];
 back=rules/.Rule[x_,y_]:>Rule[Symbol["FeAmMatch2`FORM`"<>SymbolName[y]],x];
 mtxt=formText/@(m/.rules);
 If[!FreeQ[mtxt,$Failed],Return[fail["MassSyntax","Masses must be exact numbers or polynomial expressions in mass symbols."]]];
 nmax=Max[4,Total[a]+1];
 source="#include sunset-proc.h\n#define N \""<>ToString[nmax]<>"\"\nCF F,InvDelta;\nS a1,a2,a3,m1,m2,m3,D,invdelta,eps,inveps"<>
  If[Length[rules]>0,","<>StringRiffle[SymbolName/@(Last/@rules),","],""]<>";\nset Pos2ToN:2,...,"<>ToString[Max[4,nmax]]<>";\nset Pos3ToN:3,...,"<>ToString[Max[4,nmax]]<>";\nOff Statistics;\nL Result=F("<>
  StringRiffle[Join[ToString/@a,mtxt],","]<>");\n"<>
  If[Min[a]>0,"#call "<>proc<>"\n",""]<>
  "#call OneLoopRecursion\nid F(0,m1?)=0;\n.sort\nFormat Mathematica;\n#write <result.out> \"%E\",Result\n.end\n";
 cfg=Join[config,<|"Assets"-><|"sunset-proc.h"->header|>|>];
 <|"Source"->source,"Config"->cfg,"BackRules"->back,"Recurrence"->proc|>
];

ReduceSunset[idx_List,masses_List,config_Association]:=runVacuumReduction[prepareSunsetReduction[idx,masses,config]];

(* In a vacuum tensor the projection depends on the loop labels of the
   contracted indices, independently of the external vectors and scalar
   prefactor. Use distinct dummy vectors even for repeated external legs.
   RunFORMTask verifies the reusable OPITeR jobs across amplitudes. *)
projectTensorRows[rows_,pairs_,config_]:=Catch[Module[
 {templates=<||>,dummy=Table[Unique["projectorLeg"],4],terms,slots,key,legs,n,projected,rank=0,jobs={}},
 terms=Table[
  (* Order by multiplicity, moving each contracted leg with its loop.
     Only loops carrying open indices enter the projector. Scalar products
     involving the other loop remain untouched in the prefactor. *)
  slots=Flatten[MapThread[ConstantArray,{pairs,First[row]}],1];
  slots=Flatten[Reverse[SortBy[GatherBy[slots,First],Length]],1];
  n=Length[slots];rank=Max[rank,n];
  Which[n===0,Last[row],
   OddQ[n],0, (* simultaneous reversal of all loop momenta *)
   True,
   key=First/@slots;legs=Take[dummy,n];
   If[!KeyExistsQ[templates,key],
    projected=Block[{$useTensorTemplates=False},
     ReduceVacuumTensor[Times@@MapThread[SP,{key,legs}],DeleteDuplicates[key],legs,config]];
    If[FailureQ[projected],Throw[projected,"FM2Projector"]];
    AppendTo[jobs,projected["Job"]];
    AssociateTo[templates,key->projected["Expression"]]];
   Last[row] (templates[key]/.Thread[legs->(Last/@slots)])],
  {row,rows}];
 <|"Expression"->Expand[Total[terms]/.SP[a_,b_]:>SP@@Sort[{a,b}]],
   "Stage"->"exact_D_vacuum_tensor_reduced","Rank"->rank,"Jobs"->jobs,"PhysicalCoefficients"->Null|>
],"FM2Projector"];

ReduceVacuumTensor[polynomial_,loops_List,external_List,config_Association]:=Module[
 {opiter,all,symbols,rules,back,parts,mixedSPs,mixedPairs,coeffRules,slots,powers,rem,n,rank=0,strings={},str,source,cfg,job,expr,retainAssets,incDir},
 If[Length[loops]<1||Length[loops]>2||Length[DeleteDuplicates[Join[loops,external]]]!=Length[Join[loops,external]],Return[fail["Momenta","Declare one or two distinct loop momenta and disjoint external momenta."]]];
 all=Join[loops,external];
 If[!AllTrue[all,Head[#]===Symbol&],Return[fail["Momenta","Momentum names must be symbols."]]];
 parts=DeleteDuplicates[Cases[polynomial,_SP,{0,Infinity}]];
 If[parts==={},
  If[!StringQ[formText[polynomial]],Return[fail["TensorCoefficient","Unsupported scalar coefficient."]]];
  Return[<|"Expression"->polynomial,"Stage"->"exact_D_scalar_numerator","Rank"->0,"PhysicalCoefficients"->Null|>]];
 If[!AllTrue[parts,Length[#]===2&&AllTrue[List@@#,MemberQ[all,#]&]&]||!PolynomialQ[polynomial,parts],Return[fail["TensorPolynomial","Use a polynomial in scalar products of the declared momenta."]]];
 mixedSPs=Select[parts,Xor[MemberQ[loops,#[[1]]],MemberQ[loops,#[[2]]]]&];
 If[mixedSPs==={},Return[<|"Expression"->polynomial,"Stage"->"exact_D_scalar_numerator","Rank"->0,"PhysicalCoefficients"->Null|>]];
 mixedPairs=Table[With[{lp=If[MemberQ[loops,pair[[1]]],pair[[1]],pair[[2]]]},{lp,If[lp===pair[[1]],pair[[2]],pair[[1]]]}],{pair,mixedSPs}];
 If[!AllTrue[mixedPairs,MemberQ[external,#[[2]]]&],Return[fail["TensorMomentum","Undeclared external momentum."]]];
 opiter=Lookup[DefaultToolchain[config],"OPITeRDirectory",Missing[]];
 If[!StringQ[opiter]||!FileExistsQ[FileNameJoin[{opiter,"opiter.frm"}]],Return[fail["OPITeR","Declare a directory containing opiter.frm."]]];
 coeffRules=CoefficientRules[polynomial,mixedSPs];
 If[TrueQ[$useTensorTemplates]&&TrueQ[Lookup[config,"ReuseFORMTasks",True]]&&
    AllTrue[coeffRules,Total[First[#]]<=4&],
  Return[projectTensorRows[coeffRules,mixedPairs,config]]];
 symbols=DeleteDuplicates[Cases[{polynomial,all},x_Symbol/;x=!=D,Infinity]];
 rules=Join[MapIndexed[#1->Symbol["fmV"<>ToString[First[#2]]]&,all],
    MapIndexed[#1->Symbol["fmC"<>ToString[First[#2]]]&,Complement[symbols,all,{SP}]]];
 back=rules/.Rule[x_,y_]:>Rule[Symbol["FeAmMatch2`FORM`"<>SymbolName[y]],x];
 Do[
  {powers,rem}={First[row],Last[row]};
  If[TrueQ[rem===0],Continue[]];
  slots=Flatten[MapThread[If[#2===0,{},ConstantArray[#1,#2]]&,{mixedPairs,powers}],1];
  n=Length[slots];rank=Max[rank,n];
  If[n>20,Return[fail["TensorRank","Installed OPITeR projector tables support rank at most 20."]]];
  str=formText[rem/.rules];If[!StringQ[str],Return[fail["TensorSyntax","Unsupported tensor coefficient."]]];
  AppendTo[strings,str<>"*proj("<>If[n==0,"1",StringRiffle[MapIndexed[formText[#1[[2]]/.rules]<>"(mu"<>ToString[First[#2]]<>")"&,slots],"*"]]<>")*ext()*loop("<>StringRiffle[formText/@(loops/.rules),","]<>")"<>
    StringJoin[MapIndexed["*"<>formText[#1[[1]]/.rules]<>"(mu"<>ToString[First[#2]]<>")"&,slots]]],
  {row,coeffRules}];
 If[rank===0,Return[<|"Expression"->polynomial,"Stage"->"exact_D_scalar_numerator","Rank"->0,"PhysicalCoefficients"->Null|>]];
 retainAssets=TrueQ[Lookup[config,"RetainAssetCopies",True]];
 incDir=If[retainAssets,"opiter",ExpandFileName[opiter]];
 source="#: IncDir "<>incDir<>"\n#include- opiter.frm\nOff Statistics;\nVectors "<>StringRiffle[formText/@(all/.rules),","]<>";\nSymbols fmImag;\n"<>
   If[Length[Complement[symbols,all,{SP}]]>0,"Symbols "<>StringRiffle[SymbolName/@(Complement[symbols,all,{SP}]/.rules),","]<>";\n",""]<>
   "L Result="<>StringRiffle[strings,"+" ]<>";\n#call opiter\n#call symmetrise\n"<>
   StringJoin[Flatten[Table["id ddts("<>formText[a/.rules]<>","<>formText[b/.rules]<>")="<>formText[SP[a,b]/.rules]<>";\n",{a,loops},{b,loops}]]]<>
   "id ext()=1;\nid loop(?a)=1;\n.sort\nFormat Mathematica;\n#write <result.out> \"%E\",Result\n.end\n";
 cfg=If[retainAssets,Join[config,<|"Assets"-><|"opiter"->opiter|>|>],Join[config,<|"ReadOnlyAssets"-><|"opiter"->opiter|>|>]];
 job=RunFORMTask[source,cfg];
 If[FailureQ[job],Return[job]];expr=readExpression[FileNameJoin[{job["directory"],"result.out"}]];
 If[FailureQ[expr],Return[expr]];expr=expr/.back/.SP[a_,b_]:>SP@@Sort[{a,b}];
 <|"Expression"->expr,"Stage"->"exact_D_vacuum_tensor_reduced","Rank"->rank,"Job"->job,"PhysicalCoefficients"->Null|>
];

Get[FileNameJoin[{DirectoryName[$packageFile],"HardExpansion.wl"}]];
Get[FileNameJoin[{DirectoryName[$packageFile],"Precision.wl"}]];
Get[FileNameJoin[{DirectoryName[$packageFile],"FORMJobs.wl"}]];
Get[FileNameJoin[{DirectoryName[$packageFile],"VacuumReduction.wl"}]];
Get[FileNameJoin[{DirectoryName[$packageFile],"UVPoles.wl"}]];
Get[FileNameJoin[{DirectoryName[$packageFile],"MasterIntegrals.wl"}]];
Get[FileNameJoin[{DirectoryName[$packageFile],"AmplitudeImport.wl"}]];
Get[FileNameJoin[{DirectoryName[$packageFile],"Toolchain.wl"}]];
Get[FileNameJoin[{DirectoryName[$packageFile],"ExternalProcess.wl"}]];
Get[FileNameJoin[{DirectoryName[$packageFile],"Artifacts.wl"}]];
Get[FileNameJoin[{DirectoryName[$packageFile],"ChannelAlgebra.wl"}]];
Get[FileNameJoin[{DirectoryName[$packageFile],"IntermediateCache.wl"}]];
Get[FileNameJoin[{DirectoryName[$packageFile],"Generation.wl"}]];
Get[FileNameJoin[{DirectoryName[$packageFile],"TheoryInput.wl"}]];
Get[FileNameJoin[{DirectoryName[$packageFile],"OperatorResponse.wl"}]];
Get[FileNameJoin[{DirectoryName[$packageFile],"TheoryExport.wl"}]];
Get[FileNameJoin[{DirectoryName[$packageFile],"SoftInteractions.wl"}]];
Get[FileNameJoin[{DirectoryName[$packageFile],"MatchingPlanner.wl"}]];
Get[FileNameJoin[{DirectoryName[$packageFile],"ScalarJetAlgebra.wl"}]];
Get[FileNameJoin[{DirectoryName[$packageFile],"BasisConversion.wl"}]];
Get[FileNameJoin[{DirectoryName[$packageFile],"PhysicalBasis.wl"}]];
Get[FileNameJoin[{DirectoryName[$packageFile],"TheoryAmplitudes.wl"}]];
Get[FileNameJoin[{DirectoryName[$packageFile],"DiagramCounterterms.wl"}]];
Get[FileNameJoin[{DirectoryName[$packageFile],"RunReports.wl"}]];
Get[FileNameJoin[{DirectoryName[$packageFile],"TheoryRunner.wl"}]];
Get[FileNameJoin[{DirectoryName[$packageFile],"AuxiliaryGreen.wl"}]];
Get[FileNameJoin[{DirectoryName[$packageFile],"InsertionTheory.wl"}]];
Get[FileNameJoin[{DirectoryName[$packageFile],"TheoryRenormalization.wl"}]];
Get[FileNameJoin[{DirectoryName[$packageFile],"PoleConsistency.wl"}]];
Get[FileNameJoin[{DirectoryName[$packageFile],"HardMSbar.wl"}]];
Get[FileNameJoin[{DirectoryName[$packageFile],"Provenance.wl"}]];
End[];
EndPackage[];
