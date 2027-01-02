<|"Schema" -> "feammatch2.physical-coefficient-map.v3",
 "TaskIdentity" ->
  "8006a2b86ba01a5a033be75baba97abd4c8abd4e38568cf31e4c47f90acc69b8",
 "GreenBasisIdentity" ->
  "32741215cdf29620b96b53d3c0c43c3054b2cbf7cb6af32b518dd68f83098076",
 "Tadpole" -> "MSbar", "BasisConversionCounting" -> "EFTSoftMass",
 "Rules" -> {C1 -> g1L0 + g1L1*h - g1L0*g2L1*h + g1L0^2*g3L1*h + g1L2*h^2 -
     g1L1*g2L1*h^2 + g1L0*g2L1^2*h^2 - g1L0*g2L2*h^2 + 2*g1L0*g1L1*g3L1*h^2 -
     3*g1L0^2*g2L1*g3L1*h^2 + g1L0^2*g3L2*h^2,
   C2 -> g4L0 - g1L0*g5L0 - 2*g2L1*g4L0*h + 4*g1L0*g3L1*g4L0*h + g4L1*h -
     g1L1*g5L0*h + 3*g1L0*g2L1*g5L0*h - g1L0*g5L1*h + 3*g2L1^2*g4L0*h^2 -
     2*g2L2*g4L0*h^2 + 4*g1L1*g3L1*g4L0*h^2 - 16*g1L0*g2L1*g3L1*g4L0*h^2 +
     4*g1L0*g3L2*g4L0*h^2 - 2*g2L1*g4L1*h^2 + 4*g1L0*g3L1*g4L1*h^2 +
     g4L2*h^2 - g1L2*g5L0*h^2 + 3*g1L1*g2L1*g5L0*h^2 -
     6*g1L0*g2L1^2*g5L0*h^2 + 3*g1L0*g2L2*g5L0*h^2 - g1L1*g5L1*h^2 +
     3*g1L0*g2L1*g5L1*h^2 - g1L0*g5L2*h^2,
   C3 -> -5*g4L0*g5L0 + g6L0 + 10*g3L1*g4L0^2*h + 20*g2L1*g4L0*g5L0*h -
     5*g4L1*g5L0*h - 5*g4L0*g5L1*h - 3*g2L1*g6L0*h + g6L1*h -
     50*g2L1*g3L1*g4L0^2*h^2 + 10*g3L2*g4L0^2*h^2 + 20*g3L1*g4L0*g4L1*h^2 -
     50*g2L1^2*g4L0*g5L0*h^2 + 20*g2L2*g4L0*g5L0*h^2 +
     20*g2L1*g4L1*g5L0*h^2 - 5*g4L2*g5L0*h^2 + 20*g2L1*g4L0*g5L1*h^2 -
     5*g4L1*g5L1*h^2 - 5*g4L0*g5L2*h^2 + 6*g2L1^2*g6L0*h^2 -
     3*g2L2*g6L0*h^2 - 3*g2L1*g6L1*h^2 + g6L2*h^2},
 "LoopCoefficientInputs" -> {g1L0 -> {mG2, 0}, g1L1 -> {mG2, 1},
   g1L2 -> {mG2, 2}, g2L1 -> {ZG, 1}, g2L2 -> {ZG, 2}, g3L1 -> {CBoxG, 1},
   g3L2 -> {CBoxG, 2}, g4L0 -> {C4G, 0}, g4L1 -> {C4G, 1}, g4L2 -> {C4G, 2},
   g5L0 -> {CDG, 0}, g5L1 -> {CDG, 1}, g5L2 -> {CDG, 2}, g6L0 -> {C6G, 0},
   g6L1 -> {C6G, 1}, g6L2 -> {C6G, 2}}, "GreenPrecisionCorrections" ->
  {mG2 -> -((h*lambda1^2*mL^6)/M^6) + (h*lambda1^2*mL^6*Log[M^2/mu^2])/M^6,
   ZG -> (6*h*lambda1^2*mL^4)/M^6 - (3*h*lambda1^2*mL^4*Log[M^2/mu^2])/M^6,
   CBoxG -> (-10*h*lambda1^2*mL^2)/(3*M^6) + (h*lambda1^2*mL^2*Log[M^2/mu^2])/
      M^6, C4G -> (-18*h*kappaH*lambda1^3*mL^4)/M^8 +
     (90*h*lambda1^4*mL^4)/M^8 - (18*h*lambda0*lambda1^2*mL^4)/M^6 +
     (30*h*lambda1^2*lambda2*mL^4)/M^6 +
     (12*h*kappaH*lambda1^3*mL^4*Log[M^2/mu^2])/M^8 -
     (72*h*lambda1^4*mL^4*Log[M^2/mu^2])/M^8 +
     (18*h*lambda0*lambda1^2*mL^4*Log[M^2/mu^2])/M^6 -
     (24*h*lambda1^2*lambda2*mL^4*Log[M^2/mu^2])/M^6,
   CDG -> (152*h*kappaH*lambda1^3*mL^2)/(3*M^8) - (604*h*lambda1^4*mL^2)/
      (3*M^8) + (48*h*lambda0*lambda1^2*mL^2)/M^6 -
     (242*h*lambda1^2*lambda2*mL^2)/(3*M^6) -
     (20*h*kappaH*lambda1^3*mL^2*Log[M^2/mu^2])/M^8 +
     (88*h*lambda1^4*mL^2*Log[M^2/mu^2])/M^8 -
     (20*h*lambda0*lambda1^2*mL^2*Log[M^2/mu^2])/M^6 +
     (40*h*lambda1^2*lambda2*mL^2*Log[M^2/mu^2])/M^6,
   C6G -> (-315*h*kappaH^2*lambda1^4*mL^2)/M^10 +
     (2610*h*kappaH*lambda1^5*mL^2)/M^10 - (5850*h*lambda1^6*mL^2)/M^10 -
     (540*h*kappaH*lambda0*lambda1^3*mL^2)/M^8 +
     (2700*h*lambda0*lambda1^4*mL^2)/M^8 +
     (1080*h*kappaH*lambda1^3*lambda2*mL^2)/M^8 -
     (5310*h*lambda1^4*lambda2*mL^2)/M^8 + (90*h*lambda1^4*lambdaH*mL^2)/
      M^8 - (270*h*lambda0^2*lambda1^2*mL^2)/M^6 +
     (900*h*lambda0*lambda1^2*lambda2*mL^2)/M^6 -
     (855*h*lambda1^2*lambda2^2*mL^2)/M^6 +
     (135*h*kappaH^2*lambda1^4*mL^2*Log[M^2/mu^2])/M^10 -
     (1530*h*kappaH*lambda1^5*mL^2*Log[M^2/mu^2])/M^10 +
     (4050*h*lambda1^6*mL^2*Log[M^2/mu^2])/M^10 +
     (360*h*kappaH*lambda0*lambda1^3*mL^2*Log[M^2/mu^2])/M^8 -
     (2160*h*lambda0*lambda1^4*mL^2*Log[M^2/mu^2])/M^8 -
     (540*h*kappaH*lambda1^3*lambda2*mL^2*Log[M^2/mu^2])/M^8 +
     (3510*h*lambda1^4*lambda2*mL^2*Log[M^2/mu^2])/M^8 -
     (45*h*lambda1^4*lambdaH*mL^2*Log[M^2/mu^2])/M^8 +
     (270*h*lambda0^2*lambda1^2*mL^2*Log[M^2/mu^2])/M^6 -
     (720*h*lambda0*lambda1^2*lambda2*mL^2*Log[M^2/mu^2])/M^6 +
     (540*h*lambda1^2*lambda2^2*mL^2*Log[M^2/mu^2])/M^6},
 "HigherDimGreenInputs" -> {}, "HigherDimGreenBasis" -> {},
 "HigherDimPhysicalBasis" -> {}, "ConversionMaxDimension" -> 6,
 "LoopSymbol" -> h, "Loops" -> 2, "MaxDimension" -> 6, "LightMasses" -> {mL},
 "ParameterWeights" -> <||>, "PhysicalDimensions" ->
  <|C1 -> 2, C2 -> 4, C3 -> 6|>, "GreenDigest" ->
  "d4f8a9393fd60f4f788bf08adad89023f9e1427f66be8ab30867c17797f38a84",
 "MapDigest" ->
  "7e7d2407de9dcd04016c22266561bf42e3b69583f28c936a4b851a93a5c2a88f"|>
