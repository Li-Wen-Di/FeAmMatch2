<|"Schema" -> "feammatch2.physical-coefficient-map.v2",
 "BasisConversionCounting" -> "EFTSoftMass",
 "Rules" -> {C1 -> g1L0 + g1L1*h + g1L2*h^2 - g1L0*g2L2*h^2 +
     g1L0^2*g3L2*h^2, C2 -> g4L0 + g4L1*h - g1L0*g5L1*h - 2*g2L2*g4L0*h^2 +
     4*g1L0*g3L2*g4L0*h^2 + g4L2*h^2 - g1L1*g5L1*h^2 - g1L0*g5L2*h^2,
   C3 -> -5*g4L0*g5L1*h + g6L1*h + 10*g3L2*g4L0^2*h^2 - 5*g4L1*g5L1*h^2 -
     5*g4L0*g5L2*h^2 + g6L2*h^2}, "LoopCoefficientInputs" ->
  {g1L0 -> {mG2, 0}, g1L1 -> {mG2, 1}, g1L2 -> {mG2, 2}, g2L2 -> {ZG, 2},
   g3L2 -> {CBoxG, 2}, g4L0 -> {C4G, 0}, g4L1 -> {C4G, 1}, g4L2 -> {C4G, 2},
   g5L1 -> {CDG, 1}, g5L2 -> {CDG, 2}, g6L1 -> {C6G, 1}, g6L2 -> {C6G, 2}},
 "GreenPrecisionCorrections" -> {mG2 -> 0, ZG -> 0, CBoxG -> 0, C4G -> 0,
   CDG -> 0, C6G -> 0}, "HigherDimGreenInputs" -> {},
 "HigherDimGreenBasis" -> {}, "HigherDimPhysicalBasis" -> {},
 "ConversionMaxDimension" -> 6, "LoopSymbol" -> h, "Loops" -> 2,
 "MaxDimension" -> 6, "LightMasses" -> {mL},
 "ParameterWeights" -> <|kappaH -> 1|>, "PhysicalDimensions" ->
  <|C1 -> 2, C2 -> 4, C3 -> 6|>|>
