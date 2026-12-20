(* ABC4EFT is an actual basis provider, not a table of known scalar examples.
   Supports real scalar components with no open internal indices at arbitrary dimension. *)
ClearAll[scalarExactParities,scalarTypeAllowed,translateABCHoldJet,translateABCScalar,queryABC4EFTTypes,ResolveHigherDimPhysicalBasis];
scalarExactParities[eft_]:=Catch[Module[{fields=eft["FieldSymbols"],action=eft["Lagrangian"],rules},
 Select[Rest[Subsets[fields]],Function[odd,rules=Join[Thread[odd->-odd],{ScalarJet[f_,ind_]/;MemberQ[odd,f]:>-ScalarJet[f,ind]}];
  Expand[SubstituteScalarFields[action,Thread[fields->(fields/.Thread[odd->-odd])],fields]-action]===0]]
],"FM2TheoryStage"];
scalarTypeAllowed[powers_,fields_,parities_]:=AllTrue[parities,Function[odd,EvenQ[Sum[If[MemberQ[odd,fields[[i]]],powers[[i]],0],{i,Length[fields]}]]]];
translateABCHoldJet[expr_,aliasMap_Association]:=Module[{factors,indices={},fields={}},
 factors=If[Head[expr]===Times,List@@expr,{expr}];
 Do[
  Which[
   MatchQ[factor,(Subscript|Superscript)[_,_]],
    AppendTo[indices,Symbol["FeAmMatch2`ABCLorentz`mu"<>IntegerString[Hash[factor[[2]]],16]]],
   MatchQ[factor,Power[(Subscript|Superscript)[_,_],n_Integer/;n>0]],
    indices=Join[indices,ConstantArray[Symbol["FeAmMatch2`ABCLorentz`mu"<>IntegerString[Hash[factor[[1,2]]],16]],factor[[2]]]],
   Head[factor]===Symbol&&KeyExistsQ[aliasMap,SymbolName[factor]],
    AppendTo[fields,aliasMap[SymbolName[factor]]],
   True,Return[$Failed,Module]],{factor,factors}];
 If[Length[fields]=!=1||indices==={},$Failed,ScalarJet[First[fields],indices]]
];
translateABCScalar[expression_,aliases_List]:=Catch[Module[{result=expression,aliasMap=Association[aliases]},
 result=result/.HoldPattern[h_[x_,___]]/;Head[h]===Symbol&&SymbolName[h]==="ContractDelta":>x;
 result=result/.HoldPattern[HoldForm[inner_]]:>With[{jet=translateABCHoldJet[inner,aliasMap]},If[jet===$Failed,Throw[fail["ABCOperatorSyntax","ABC4EFT returned a scalar derivative expression not supported by this adapter."],"FM2TheoryStage"],jet]];
 result=result/.s_Symbol/;KeyExistsQ[aliasMap,SymbolName[s]]:>aliasMap[SymbolName[s]];
 If[!FreeQ[result,_HoldForm|_DisplayForm|_Subscript|_Superscript],Throw[fail["ABCOperatorSyntax","ABC4EFT returned a scalar tensor expression not supported by this adapter."],"FM2TheoryStage"]];
 Expand[result]
],"FM2TheoryStage"];
queryABC4EFTTypes[eft_Association,types_List,directory_String,stem_String,config_Association]:=Catch[Module[
 {fields=eft["FieldSymbols"],modelNames,aliases,abc,wolfram,out=ExpandFileName[directory],script,resultFile,source,job,raw,operators={},evidence={},matrix,mbasis,activeCols,translated,type,combined,terms,canonical},
 If[types==={},Throw[<|"Operators"->{},"Queries"->{},"RawResult"->Null|>,"FM2TheoryStage"]];
 abc=Lookup[config,"ABC4EFTDirectory",Missing[]];wolfram=Lookup[config,"WolframExecutable",Missing[]];
 If[!StringQ[abc]||!FileExistsQ[FileNameJoin[{abc,"Kernel","init.m"}]]||!StringQ[wolfram]||!FileExistsQ[wolfram],Throw[fail["ABCDependency","Declare ABC4EFTDirectory and WolframExecutable for automatic physical-basis generation."],"FM2TheoryStage"]];
 If[!DirectoryQ[out],CreateDirectory[out,CreateIntermediateDirectories->True]];
 modelNames=Table["fmfield"<>ToString[i],{i,Length[fields]}];aliases=Thread[modelNames->fields];
 script=FileNameJoin[{out,stem<>".wl"}];resultFile=FileNameJoin[{out,stem<>"-raw.wl"}];
 source="$HistoryLength=0;Get["<>ToString[FileNameJoin[{ExpandFileName[abc],"Kernel","init.m"}],InputForm]<>"];\nABC4EFT`ModelIni[Global`fmModel];\n"<>
  "hermitianKey=SelectFirst[First/@Options[ABC4EFT`AddField],SymbolName[#]===\"Hermitian\"&];\n"<>
  StringJoin[Table["With[{key=hermitianKey},ABC4EFT`AddField[Global`fmModel,"<>ToString[name,InputForm]<>",0,{},key->True]];\n",{name,modelNames}]]<>
  "workingKey=SelectFirst[First/@Options[ABC4EFT`GetBasisForType],SymbolName[#]===\"Working\"&];\ndesymKey=SelectFirst[First/@Options[ABC4EFT`GetBasisForType],SymbolName[#]===\"DeSym\"&];\nresults={};\n"<>
  StringJoin[Table[type=Times@@MapThread[Power,{modelNames,row["Powers"]}] "D"^row["Derivatives"];
    "AppendTo[results,With[{wk=workingKey,dk=desymKey},TimeConstrained[ABC4EFT`GetBasisForType[Global`fmModel,"<>ToString[type,InputForm]<>",wk->True,dk->False],120,$Failed]]];\n",{row,types}]]<>
  "Put[results,"<>ToString[resultFile,InputForm]<>"];If[FreeQ[results,$Failed],Print[\"FM2_ABC_SUCCESS\"];Exit[0],Exit[2]];\n";
 Export[script,source,"Text"];job=runExternal[{wolfram,"-script",script},out,stem];If[FailureQ[job],Throw[job,"FM2TheoryStage"]];
 If[!FileExistsQ[resultFile]||!StringContainsQ[job["StandardOutput"],"FM2_ABC_SUCCESS"],Throw[fail["ABCOutput","ABC4EFT did not confirm a complete basis result."],"FM2TheoryStage"]];
 raw=Get[resultFile];If[!ListQ[raw]||Length[raw]=!=Length[types],Throw[fail["ABCOutput","ABC4EFT basis result has the wrong number of types."],"FM2TheoryStage"]];
 Do[
  If[!AssociationQ[raw[[i]]],Throw[fail["ABCOutput","A basis type returned no supported Association."],"FM2TheoryStage"]];
  If[raw[[i]]===<||>,AppendTo[evidence,<|"Type"->types[[i]],"Rank"->0|>];Continue[]];
  If[!KeyExistsQ[raw[[i]],"m-basis"]||!KeyExistsQ[raw[[i]],"Kpm"],Throw[fail["ABCWorkingOutput","Expected actual Working m-basis and Kpm from ABC4EFT."],"FM2TheoryStage"]];
  mbasis=raw[[i]]["m-basis"];matrix=raw[[i]]["Kpm"];
  If[!MatrixQ[matrix]||Dimensions[matrix][[2]]=!=Length[mbasis],Throw[fail["ABCMatrix","ABC physical-to-monomial matrix has inconsistent dimensions."],"FM2TheoryStage"]];
  (* Only translate columns that appear with a nonzero coefficient in Kpm.
     This skips identically vanishing Levi-Civita scalar monomials emitted in m-basis. *)
  activeCols=Select[Range[Length[mbasis]],AnyTrue[matrix[[All,#]],#=!=0&]&];
  If[activeCols==={},AppendTo[evidence,<|"Type"->types[[i]],"Rank"->0|>];Continue[]];
  translated=translateABCScalar[#,aliases]&/@mbasis[[activeCols]];
  If[AnyTrue[translated,FailureQ],Throw[SelectFirst[translated,FailureQ],"FM2TheoryStage"]];
  combined=Expand/@(matrix[[All,activeCols]].translated);
  Do[
   terms=ExtractScalarTerms[Join[eft,<|"Lagrangian"->op|>]];If[FailureQ[terms],Throw[terms,"FM2TheoryStage"]];
   canonical=scalarCanonicalAction[terms];
   If[canonical=!=0,AppendTo[operators,<|"Operator"->canonical,"Type"->types[[i]],"Dimension"->types[[i]]["Dimension"]|>]],
   {op,combined}];
  AppendTo[evidence,<|"Type"->types[[i]],"Rank"->Length[matrix]|>],{i,Length[types]}];
 <|"Operators"->operators,"Queries"->evidence,"RawResult"->resultFile|>
],"FM2TheoryStage"];
ResolvePhysicalBasis[eft_Association,request_Association,directory_String,config_Association]:=Catch[Module[
 {choice=Lookup[request,"PhysicalBasis",Automatic],dimension=Lookup[request,"MaxDimension",6],fields=eft["FieldSymbols"],parities,types,queried,operators,evidence,low,wc={},parameters,coefficient,action,mu=Unique["physicalLorentz"],physical,out=ExpandFileName[directory],abc,translated,normalization,index=0},
 If[choice=!=Automatic,Throw[If[AssociationQ[choice]&&Lookup[choice,"Kind",""]==="EFT",choice,LoadEFTModel[choice]],"FM2TheoryStage"]];
 If[Length[fields]>4,Throw[fail["ABCCapability","The automatic component-scalar adapter currently supports at most four real singlets. Supply a supported explicit physical action otherwise."],"FM2TheoryStage"]];
 abc=Lookup[config,"ABC4EFTDirectory",Missing[]];
 parities=scalarExactParities[eft];
 types=Flatten[Table[Table[<|"Powers"->p,"Derivatives"->d,"Dimension"->n+d|>,{p,Select[Tuples[Range[0,n],Length[fields]],Total[#]===n&&scalarTypeAllowed[#,fields,parities]&]}],{n,4,dimension},{d,0,dimension-n,2}],2];
 types=Select[types,#["Dimension"]>4&];
 queried=queryABC4EFTTypes[eft,types,out,"abc-basis",config];If[FailureQ[queried],Throw[queried,"FM2TheoryStage"]];
 operators=Lookup[queried["Operators"],"Operator",{}];evidence=queried["Queries"];
 (* Canonical kinetic terms and all symmetry-allowed low-dimensional potential
    structures are managed here; they are not inferred from an ABC massless EOM. *)
 low=Flatten[Table[Times@@MapThread[Power,{fields,p}] /Times@@(Factorial/@p),{n,1,4},{p,Select[Tuples[Range[0,n],Length[fields]],Total[#]===n&&scalarTypeAllowed[#,fields,parities]&]}]];
 parameters=Association[Table[f["Mass"]-><|"Dimension"->1,"Value"->1|>,{f,eft["Fields"]}]];
 action=Total[ScalarJet[#,{mu}]^2/2&/@fields];
 Do[index++;coefficient=Symbol["FeAmMatch2`Physical"<>StringTake[eft["Identity"],12]<>"`C"<>ToString[index]];
  translated=ExtractScalarTerms[Join[eft,<|"Lagrangian"->operator|>]];If[FailureQ[translated],Throw[translated,"FM2TheoryStage"]];
  normalization=If[MemberQ[low,operator],1,Times@@(Factorial/@Values[Counts[First[translated]["Fields"]]])];
  AppendTo[wc,coefficient];AssociateTo[parameters,coefficient-><|"Dimension"->4-First[translated]["OperatorDimension"],"Value"->1/13|>];action-=coefficient operator/normalization,{operator,Join[low,operators]}];
 physical=LoadEFTModel[<|"Schema"->"feammatch2.theory.v2","Name"->"ABCPhysical","Fields"->eft["Fields"],"Parameters"->parameters,"WilsonCoefficients"->wc,"Lagrangian"->action|>];
 If[FailureQ[physical],Throw[physical,"FM2TheoryStage"]];
 physical=Join[physical,<|"Provider"-><|"Name"->"ABC4EFT","Directory"->ExpandFileName[abc],"InitSHA256"->IntegerString[FileHash[FileNameJoin[{abc,"Kernel","init.m"}],"SHA256"],16,64],"Queries"->evidence,"RawResult"->queried["RawResult"],"ExactSignParities"->parities,
 "Scope"->"Real scalar singlets; massless derivative types with <=3 legs vanish by momentum conservation and are excluded before querying. Non-discrete internal symmetries require an explicit component basis."|>|>];
 Put[physical,FileNameJoin[{out,"physical.wl"}]];physical
],"FM2TheoryStage"];
ResolveHigherDimPhysicalBasis[eft_Association,basePhysical_Association,request_Association,conversionDim_Integer,directory_String,config_Association]:=Catch[Module[
 {maxDim=Lookup[request,"MaxDimension",6],fields=basePhysical["FieldSymbols"],parities,types,queried,ops,parameters=basePhysical["Parameters"],
  wc=basePhysical["WilsonCoefficients"],action=basePhysical["Lagrangian"],added={},index=0,identity,c,norm,terms,extended,dep,existingHigh},
 If[conversionDim<=maxDim,Throw[<|"ExtendedPhysical"->basePhysical,"AddedOperators"->{},"HigherCoefficients"->{},"Queries"->{}|>,"FM2TheoryStage"]];
 (* If an explicit user physical basis already declares operators above maxDim, preserve them as supplied. *)
 existingHigh=Select[basePhysical["Terms"],#["OperatorDimension"]>maxDim&&#["FieldDegree"]<=maxDim&&#["Coefficient"]=!=0&];
 If[Lookup[request,"PhysicalBasis",Automatic]=!=Automatic&&existingHigh=!={},
  Throw[<|"ExtendedPhysical"->basePhysical,"AddedOperators"->{},"HigherCoefficients"->{},"Queries"->{},"Source"->"ExplicitPhysicalBasis"|>,"FM2TheoryStage"]];
 If[Length[fields]>4,Throw[fail["ABCCapability","Automatic higher-dimensional physical basis generation supports at most four real singlets."],"FM2TheoryStage"]];
 parities=scalarExactParities[eft];
 (* Only operators with field degree n <= maxDim and maxDim < n + d <= conversionDim
    can contribute to physical-basis conversion of dimension <= maxDim operators. *)
 types=Flatten[Table[
  Table[<|"Powers"->p,"Derivatives"->d,"Dimension"->n+d|>,
   {p,Select[Tuples[Range[0,n],Length[fields]],Total[#]===n&&scalarTypeAllowed[#,fields,parities]&]}],
  {n,4,maxDim},{d,2,conversionDim-n,2}],2];
 types=Select[types,#["Dimension"]>maxDim&&#["Dimension"]<=conversionDim&];
 queried=queryABC4EFTTypes[basePhysical,types,directory,"abc-higher-basis",config];
 If[FailureQ[queried],Throw[queried,"FM2TheoryStage"]];
 ops=queried["Operators"];
 identity=StringTake[theoryIdentity[{basePhysical["Identity"],conversionDim}],12];
 Do[
  index++;c=Symbol["FeAmMatch2`HigherPhysical"<>identity<>"`H"<>ToString[index]];
  terms=ExtractScalarTerms[Join[basePhysical,<|"Lagrangian"->row["Operator"]|>]];If[FailureQ[terms],Throw[terms,"FM2TheoryStage"]];
  norm=Times@@(Factorial/@Values[Counts[First[terms]["Fields"]]]);
  AppendTo[wc,c];AssociateTo[parameters,c-><|"Dimension"->4-row["Dimension"],"Value"->1/107|>];
  action-=c row["Operator"]/norm;
  AppendTo[added,<|"Coefficient"->c,"Operator"->(-row["Operator"]/norm),"RawABCOperator"->row["Operator"],"Dimension"->row["Dimension"],"Type"->row["Type"]|>],
  {row,ops}];
 extended=If[added==={},basePhysical,
  LoadEFTModel[Join[basePhysical,<|"Parameters"->parameters,"WilsonCoefficients"->wc,"Lagrangian"->action|>]]];
 If[FailureQ[extended],Throw[extended,"FM2TheoryStage"]];
 dep=CheckLinearDependence[extended];
 If[FailureQ[dep]||!TrueQ[dep["Independent"]],Throw[fail["HigherPhysicalBasisDependent","ABC4EFT higher-dimensional physical operators are linearly dependent."],"FM2TheoryStage"]];
 <|"ExtendedPhysical"->extended,"AddedOperators"->added,"HigherCoefficients"->Lookup[added,"Coefficient",{}],
   "Queries"->queried["Queries"],"RawResult"->queried["RawResult"],"Source"->"ABC4EFT"|>
],"FM2TheoryStage"];
