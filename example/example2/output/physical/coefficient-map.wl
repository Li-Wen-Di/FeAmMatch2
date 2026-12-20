<|"Schema" -> "feammatch2.physical-coefficient-map.v1", 
 "Rules" -> {C1 -> g1L0 + g1L1*h + g1L2*h^2 - g1L0*g2L2*h^2 + 
     g1L0^2*g3L2*h^2, C2 -> g4L0 + g4L1*h - g1L0*g5L1*h - 24*g1L0^2*g7L1*h - 
     24*g1L0^2*g8L1*h + (8*g1L0^2*g9L1*h)/3 - 2*g2L2*g4L0*h^2 + 
     4*g1L0*g3L2*g4L0*h^2 + g4L2*h^2 - g1L1*g5L1*h^2 - g1L0*g5L2*h^2 - 
     48*g1L0*g1L1*g7L1*h^2 - 48*g1L0*g1L1*g8L1*h^2 + 
     (16*g1L0*g1L1*g9L1*h^2)/3, C3 -> 720*g10L1*g1L0*h - 5*g4L0*g5L1*h + 
     g6L1*h - 336*g1L0*g4L0*g7L1*h - 240*g1L0*g4L0*g8L1*h + 
     (112*g1L0*g4L0*g9L1*h)/3 + 720*g10L1*g1L1*h^2 + 10*g3L2*g4L0^2*h^2 - 
     5*g4L1*g5L1*h^2 + (11*g1L0*g5L1^2*h^2)/2 - 5*g4L0*g5L2*h^2 + g6L2*h^2 - 
     336*g1L1*g4L0*g7L1*h^2 - 336*g1L0*g4L1*g7L1*h^2 + 
     (2496*g1L0^2*g5L1*g7L1*h^2)/5 - 240*g1L1*g4L0*g8L1*h^2 - 
     240*g1L0*g4L1*g8L1*h^2 + 408*g1L0^2*g5L1*g8L1*h^2 + 
     (112*g1L1*g4L0*g9L1*h^2)/3 + (112*g1L0*g4L1*g9L1*h^2)/3 - 
     (100*g1L0^2*g5L1*g9L1*h^2)/3}, "LoopCoefficientInputs" -> 
  {g1L0 -> {mG2, 0}, g1L1 -> {mG2, 1}, g1L2 -> {mG2, 2}, g2L2 -> {ZG, 2}, 
   g3L2 -> {CBoxG, 2}, g4L0 -> {C4G, 0}, g4L1 -> {C4G, 1}, g4L2 -> {C4G, 2}, 
   g5L1 -> {CDG, 1}, g5L2 -> {CDG, 2}, g6L1 -> {C6G, 1}, g6L2 -> {C6G, 2}}, 
 "GreenPrecisionCorrections" -> {mG2 -> 0, ZG -> 0, CBoxG -> 0, C4G -> 0, 
   CDG -> 0, C6G -> 0}, "HigherDimGreenInputs" -> 
  {g7L1 -> -1/1440*lambda2^2/M^4, g8L1 -> lambda2^2/(480*M^4), 
   g9L1 -> lambda2^2/(240*M^4), g10L1 -> lambda2^3/(240*M^4)}, 
 "HigherDimGreenBasis" -> {<|"Coefficient" -> G1, 
    "Operator" -> phi^3*ScalarJet[phi, {mu1, mu1, mu2, mu2}], 
    "Channel" -> {phi, phi, phi, phi}, "DerivativeOrder" -> 4, 
    "Dimension" -> 8|>, <|"Coefficient" -> G2, 
    "Operator" -> phi^2*ScalarJet[phi, {mu1, mu1}]*
      ScalarJet[phi, {mu2, mu2}], "Channel" -> {phi, phi, phi, phi}, 
    "DerivativeOrder" -> 4, "Dimension" -> 8|>, <|"Coefficient" -> G3, 
    "Operator" -> phi^2*ScalarJet[phi, {mu1, mu2}]^2, 
    "Channel" -> {phi, phi, phi, phi}, "DerivativeOrder" -> 4, 
    "Dimension" -> 8|>, <|"Coefficient" -> G4, 
    "Operator" -> phi^5*ScalarJet[phi, {mu1, mu1}], 
    "Channel" -> {phi, phi, phi, phi, phi, phi}, "DerivativeOrder" -> 2, 
    "Dimension" -> 8|>}, "HigherDimPhysicalBasis" -> 
  {<|"Coefficient" -> H1, "Operator" -> 
     ((-2*phi*ScalarJet[phi, {mu1}]*ScalarJet[phi, {mu2}]*
         ScalarJet[phi, {mu1, mu2}])/3 - 
       (4*phi^2*ScalarJet[phi, {mu1, mu2}]^2)/3)/24, 
    "RawABCOperator" -> (2*phi*ScalarJet[phi, {mu1}]*ScalarJet[phi, {mu2}]*
        ScalarJet[phi, {mu1, mu2}])/3 + 
      (4*phi^2*ScalarJet[phi, {mu1, mu2}]^2)/3, "Dimension" -> 8, 
    "Type" -> <|"Powers" -> {4}, "Derivatives" -> 4, "Dimension" -> 8|>|>, 
   <|"Coefficient" -> H2, "Operator" -> (phi*ScalarJet[phi, {mu3}]*
       ScalarJet[phi, {mu1, mu2}]*ScalarJet[phi, {mu1, mu2, mu3}])/12, 
    "RawABCOperator" -> -2*phi*ScalarJet[phi, {mu3}]*
      ScalarJet[phi, {mu1, mu2}]*ScalarJet[phi, {mu1, mu2, mu3}], 
    "Dimension" -> 10, "Type" -> <|"Powers" -> {4}, "Derivatives" -> 6, 
      "Dimension" -> 10|>|>, <|"Coefficient" -> H3, 
    "Operator" -> ((4*phi^2*ScalarJet[phi, {mu1}]^2*ScalarJet[phi, {mu2}]^2)/
        5 - (12*phi^3*ScalarJet[phi, {mu1}]*ScalarJet[phi, {mu2}]*
         ScalarJet[phi, {mu1, mu2}])/5 - 
       (26*phi^4*ScalarJet[phi, {mu1, mu2}]^2)/15)/720, 
    "RawABCOperator" -> (-4*phi^2*ScalarJet[phi, {mu1}]^2*
        ScalarJet[phi, {mu2}]^2)/5 + (12*phi^3*ScalarJet[phi, {mu1}]*
        ScalarJet[phi, {mu2}]*ScalarJet[phi, {mu1, mu2}])/5 + 
      (26*phi^4*ScalarJet[phi, {mu1, mu2}]^2)/15, "Dimension" -> 10, 
    "Type" -> <|"Powers" -> {6}, "Derivatives" -> 4, "Dimension" -> 10|>|>}, 
 "ConversionMaxDimension" -> 10, "LoopSymbol" -> h, "Loops" -> 2, 
 "MaxDimension" -> 6, "LightMasses" -> {mL}, 
 "ParameterWeights" -> <|kappaH -> 1|>, "PhysicalDimensions" -> 
  <|C1 -> 2, C2 -> 4, C3 -> 6|>|>
