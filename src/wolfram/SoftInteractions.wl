(* The field redefinition assumes a soft matched mass matrix and soft
   dimension-one light couplings. Only diagonal masses have independent
   UV mass inputs available for threshold tuning in this workflow. *)
checkSoftInteractions[task_,action_,stage_]:=Catch[Module[
 {fields=task["EFT"]["FieldSymbols"],uv=task["UV"],weights,scale,rows,powers,n,minimum,hard,op},
 weights=Join[Association[Table[f["Mass"]->1,{f,Select[uv["Fields"],#["Role"]==="light"&]}]],
   task["Request"]["ParameterWeights"]];
 rows=CoefficientRules[Expand[action/._ScalarJet->0],fields];
 Do[
  powers=First[row];n=Total[powers];
  If[n<1||n>3||(n===2&&Max[powers]===2),Continue[]];
  op=Times@@MapThread[Power,{fields,powers}];
  If[n===1,Throw[Failure["LightTadpoleConversion",<|"MessageTemplate"->"Remove the light tadpole before field-degree pruning.",
    "Stage"->stage,"Operator"->op,"Coefficient"->Last[row]|>],"FM2TheoryStage"]];
  minimum=4-n;
  hard=Factor[scaledPolynomialCut[Last[row]/.KeyValueMap[#1->scale^#2 #1&,weights],scale,minimum-1]];
  If[hard=!=0,Throw[Failure[If[n===3,"HardLightCubic","HardLightMassMixing"],
    <|"MessageTemplate"->If[n===3,
      "The light cubic must have soft weight at least one. Declare genuine soft couplings in ParameterWeights and check hard thresholds.",
      "Light mass mixing must have soft weight at least two. Resolve the hard mixing before conversion."],
      "Stage"->stage,"Operator"->op,"MinimumSoftWeight"->minimum,"HardPart"->hard|>],"FM2TheoryStage"]],
  {row,rows}];
 True
],"FM2TheoryStage"];
