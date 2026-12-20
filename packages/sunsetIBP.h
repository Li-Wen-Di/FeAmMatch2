*** General IBP recurrence. The determinant is det(A) = m2^2*Delta(m1,m2,m3).
*** Only m2 is required to be nonzero. Either or both other masses may vanish.
#procedure GeneralTwoLoopRecursion
*** Scaleless integrals vanish.
    id F(a1?, a2?, a3?, 0, 0, 0) = 0;

*** Use the permutation symmetry of the sunset integral to place a nonzero mass in slot 2.
*** F(a1,a2,a3,m1,m2,m3) = F(a2,a1,a3,m2,m1,m3) = F(a3,a2,a1,m3,m2,m1)
    id F(a1?, a2?, a3?, m1?, 0, m3?) = F(a1, a3, a2, m1, m3, 0);

    id F(a1?, a2?, a3?, 0, 0, m3?) = F(a1, a3, a2, 0, m3, 0);
    id F(a1?, a2?, a3?, m1?, 0, 0) = F(a2, a1, a3, 0, m1, 0);

*** Factor out the common InvDelta. Track extra powers using invdelta and substitute at the end.
    id F(a1?, a2?, a3?, m1?, m2?, m3?) = F(a1, a2, a3, m1, m2, m3)*InvDelta(m1, m2, m3);

*** Each IBP step lowers a1+a2+a3 by one. Iterate over the total power in descending order.
*** a1+a2+a3 = nt = N-n = N->4
    #do n = 0,{'N'-4}

*** a2+1=i(2->N-n-2) a1=j(1->N-n-i-1) a3=N-n-i-j
        #do i = 2,{'N'-'n'-2}
            #do j = 1,{'N'-'n'-'i'-1}
                id F('j', 'i', {'N'-'n'-'i'-'j'}, m1?, m2?, m3?) = invdelta /(('i'-1)*m2^2) *(
                    ( 'j'*(m2^2-m3^2)*(m2^2-m1^2+m3^2)+{'N'-'n'-'i'-'j'}*(m2^2-m1^2)*(m1^2+m2^2-m3^2)+D*m2^2*(-m2^2+m1^2+m3^2) ) * F('j', 'i'-1, {'N'-'n'-'i'-'j'}, m1, m2, m3)
                    + 'j'*m1^2*(m2^2-m1^2+m3^2) * ( F('j'+1, 'i'-1, {'N'-'n'-'i'-'j'}-1, m1, m2, m3)-F('j'+1, 'i'-2, {'N'-'n'-'i'-'j'}, m1, m2, m3) )
                    + {'N'-'n'-'i'-'j'}*m3^2*(m1^2+m2^2-m3^2) * ( F('j'-1, 'i'-1, {'N'-'n'-'i'-'j'}+1, m1, m2, m3)-F('j', 'i'-2, {'N'-'n'-'i'-'j'}+1, m1, m2, m3) ) )
                    - F('j', 'i'-1, {'N'-'n'-'i'-'j'}, m1, m2, m3)/m2^2;
            #enddo
            .sort
        #enddo

*** a2=1 a1+1=i(2->N-n-1-1) a3=N-n-i-1
        #do i = 2,{'N'-'n'-2}
            id F('i', 1, {'N'-'n'-'i'-1},m1?, m2?, m3?) = invdelta/('i'-1) *(
                ( 2*{'N'-'n'-'i'-1}*(m1^2-m2^2)+('i'-1)*(m1^2-m2^2-3*m3^2)+D*(m2^2-m1^2+m3^2) ) * F('i'-1, 1, {'N'-'n'-'i'-1}, m1, m2, m3)
                + 2*{'N'-'n'-'i'-1}*m3^2 * ( F('i'-1, 0, {'N'-'n'-'i'-1}+1, m1, m2, m3)-F('i'-2, 1, {'N'-'n'-'i'-1}+1, m1, m2, m3) )
                + ('i'-1)*(m1^2-m2^2+m3^2) * ( F('i', 1, {'N'-'n'-'i'-1}-1, m1, m2, m3)-F('i', 0, {'N'-'n'-'i'-1}, m1, m2, m3) )
            );
        #enddo

*** a1=a2=1 a3>=2
        id F(1, 1, a3?Pos2ToN, m1?, m2?, m3?) = invdelta /(a3-1) *(
            ( (-3*(a3-1)+D)*m1^2 + (-(a3-1)+D-2)*(m2^2-m3^2) )*F(1, 1, a3-1, m1, m2, m3)
            + (a3-1)*(m1^2-m2^2+m3^2) * ( F(0, 1, a3, m1, m2, m3)-F(1, 0, a3, m1, m2, m3) )
            + 2*m1^2 * ( F(2, 0, a3-1, m1, m2, m3)-F(2, 1, a3-2, m1, m2, m3) ) 
        );
    #enddo

*** Replace InvDelta with its explicit expression.
    repeat;
        id InvDelta(m1?, m2?, m3?)*invdelta = InvDelta(m1, m2, m3)/( 2*(m1^2*m2^2+m1^2*m3^2+m2^2*m3^2) - (m1^4+m2^4+m3^4) );
    endrepeat;
    id InvDelta(m1?, m2?, m3?) = 1;
    .sort
#endprocedure



*** Collinear masses with all three propagator masses nonzero: m1 + m2 = m3.
*** Equation (2.4) of Recursion-free solution for two-loop vacuum integrals with collinear masses.
*** Their propagators are 1/(k^2+m^2). Lowering the total propagator power produces a relative minus sign.
*** Before applying this relation, place m1+m2 in slot 3 of F(a1,a2,a3,m1,m2,m1+m2).
#procedure NonEqZeroCollinearTwoLoopRecursion
*** a1,a2,a3>=1
    #do i = 1,'N'
        id F(a1?pos_, a2?pos_, a3?pos_, m1?, m2?, m3?) =
            (  (m1*(D+2-a1-a2-a3)+m2*a3-m3*a2) *F(a1-1,a2,a3,m1,m2,m3)
               +(m1*a3+m2*(D+2-a1-a2-a3)-m3*a1) *F(a1,a2-1,a3,m1,m2,m3)
               +(m1*a2+m2*a1-m3*(D+2-a1-a2-a3)) *F(a1,a2,a3-1,m1,m2,m3)
            )  /( 2*m1*m2*m3*(D+3-2*a1-2*a2-2*a3) );
        .sort
    #enddo
#endprocedure



*** m1=0, m2=m3=m
*** Equation (2.15) of Recursion-free solution for two-loop vacuum integrals with collinear masses.
*** Their propagators are 1/(k^2+m^2). Lowering the total propagator power produces a relative minus sign.
*** The first mass vanishes and m2 = m3 = m.
#procedure OneEqZeroCollinearTwoLoopRecursion
*** Set the first mass to zero.
    id F(a1?, a2?, a3?, m1?, 0, m1?) = F(a2, a1, a3, 0, m1, m1);
    id F(a1?, a2?, a3?, m1?, m1?, 0) = F(a3, a2, a1, 0, m1, m1);

*** Lower a1 only, for a1 >= 1.
    #do i = 1,'N'
        id F(a1?pos_, a2?pos_, a3?pos_, 0, m2?, m2?) = (D-2*(a1-1)-2*a2) *(D-2*(a1-1)-2*a3) *(D-(a1-1)-a2-a3) *F(a1-1, a2, a3, 0, m2, m2) /(
            2*m2^2 *(D-2-2*(a1-1)) *(D-1-2*(a1-1)-a2-a3) *(D-2*(a1-1)-a2-a3));
        .sort
    #enddo
#endprocedure



*** Collinear masses with all three propagator masses nonzero: m1 + m2 = m3.
*** Equation (2.4) of Recursion-free solution for two-loop vacuum integrals with collinear masses.
*** Their propagators are 1/(k^2+m^2). Lowering the total propagator power produces a relative minus sign.
*** Before applying this relation, place m1+m2 in slot 3 of F(a1,a2,a3,m1,m2,m1+m2).
#procedure NonEqZeroCollinearTwoLoopRecursionEps
*** a1,a2,a3>=1
    #do i = 1,'N'
        id F(a1?pos_, a2?pos_, a3?pos_, m1?, m2?, m3?) =
            (  (m1*(D+2-a1-a2-a3)+m2*a3-m3*a2) *F(a1-1,a2,a3,m1,m2,m3)
               +(m1*a3+m2*(D+2-a1-a2-a3)-m3*a1) *F(a1,a2-1,a3,m1,m2,m3)
               +(m1*a2+m2*a1-m3*(D+2-a1-a2-a3)) *F(a1,a2,a3-1,m1,m2,m3)
            ) /( 2*m1*m2*m3 )
            * ( 1/( 7-2*a1-2*a2-2*a3) 
                + (2*eps)/(7-2*a1-2*a2-2*a3)^2
                + (4*eps^2)/(7-2*a1-2*a2-2*a3)^3 );
        .sort
    #enddo
#endprocedure



*** m1=0, m2=m3=m
*** Equation (2.15) of Recursion-free solution for two-loop vacuum integrals with collinear masses.
*** Their propagators are 1/(k^2+m^2). Lowering the total propagator power produces a relative minus sign.
*** The first mass vanishes and m2 = m3 = m.
#procedure OneEqZeroCollinearTwoLoopRecursionEps
*** Set the first mass to zero.
    id F(a1?, a2?, a3?, m1?, 0, m1?) = F(a2, a1, a3, 0, m1, m1);
    id F(a1?, a2?, a3?, m1?, m1?, 0) = F(a3, a2, a1, 0, m1, m1);

*** Lower a1 only, for a1 >= 3 and a2,a3 >= 1.
    #do i = 1,'N'
        id F( a1?Pos3ToN, a2?pos_, a3?pos_, 0, m2?, m2? ) = ( (-2+a1)^2*(-3+a1+a2)*(-3+a1+a3)*(-5+a1+a2+a3)*(-6+2*a1+a2+a3)^2*(-5+2*a1+a2+a3)^2 + (-2+a1)*(-6+2*a1+a2+a3)*(-5+2*a1+a2+a3)*(-2*(-2+a1)*(-3+a1+a2)*(-3+a1+a3)*(-5+a1+a2+a3)*(-6+2*a1+a2+a3)+(-5+2*a1+a2+a3)*(-2*(-2+a1)*(-3+a1+a2)*(-3+a1+a3)*(-5+a1+a2+a3)+(-6+2*a1+a2+a3)*(2*(-2+a1)*(-3+a1+a2)*(-3+a1+a3)+(-5+a1+a2+a3)*(3+(-4+a1)*a1+a2+a3-a2*a3))))*eps + (4*(-2+a1)^2*(-3+a1+a2)*(-3+a1+a3)*(-5+a1+a2+a3)*(-6+2*a1+a2+a3)^2-2*(-2+a1)*(-6+2*a1+a2+a3)*(-5+2*a1+a2+a3)*(-2*(-2+a1)*(-3+a1+a2)*(-3+a1+a3)*(-5+a1+a2+a3)+(-6+2*a1+a2+a3)*(2*(-2+a1)*(-3+a1+a2)*(-3+a1+a3)+(-5+a1+a2+a3)*(3+(-4+a1)*a1+a2+a3-a2*a3)))+(-5+2*a1+a2+a3)^2*(4*(-2+a1)^2*(-3+a1+a2)*(-3+a1+a3)*(-5+a1+a2+a3)+(-6+2*a1+a2+a3)^2*(-17-12*a1^2+2*a1^3+a2^2*(-1+a3)+a2*(-2+a3)*(-1+a3)-(-2+a3)*a3+a1*(23+a2+a3-a2*a3))-2*(-2+a1)*(-6+2*a1+a2+a3)*(2*(-2+a1)*(-3+a1+a2)*(-3+a1+a3)+(-5+a1+a2+a3)*(3+(-4+a1)*a1+a2+a3-a2*a3))))*eps^2 ) *F(a1-1,a2,a3,0,m2,m2) /( (-2+a1)^3*(-6+2*a1+a2+a3)^3*(-5+2*a1+a2+a3)^3*m2^2 ) ;
    #enddo
    .sort

*** Lower a1 only, for a1 = 2 and a2 = a3 = 1.
    id F( 2,1,1, 0, m2?, m2? ) = -((1 - 4*eps + 8*eps^2)/(2*m2^2)) *F(1,1,1,0,m2,m2) ;
*** Lower a1 only, for a1 = 2 and nonzero a2+a3 different from 2.
    id F( 2, a2?pos_, a3?pos_, 0, m2?, m2? ) = F(1,a2,a3,0,m2,m2) * ( -2*(-1+a2)*(-1+a3)*(-3+a2+a3)*(-2+a2+a3)^3*(-1+a2+a3)^2 + (-2+a2+a3)^2*(-1+a2+a3)^3*(-10+a2^3+a2^2*(-7+3*a3)+a3*(14+(-7+a3)*a3)+a2*(14+3*(-4+a3)*a3))+((-1+a2)*(-1+a3)*(-3+a2+a3)*(-2+a2+a3)^3*(-1+a2+a3)^3)/eps - (-2+a2+a3)*(-1+a2+a3)*(16+a2*(-24+(-3+a2)*a2*(1+(-6+a2)*a2))-24*a3+(-3+a2)^2*a2*(6+a2)*a3-(3+a2*(27+2*(-9+a2)*a2))*a3^2+(19-2*a2^2)*a3^3+(-9+a2)*a3^4+a3^5)*eps + 2*(a2^6+2*a2^5*(-6+a3)-a2^4*(-40+a3*(12+a3))-4*a2^3*(11+a3*(2+(-6+a3)*a3))-a2^2*(17+a3*(-108+a3*(96+(-24+a3)*a3)))+(-1+a3)*(32+a3*(-32+(-3+a3)*a3*(5+(-8+a3)*a3)))+2*a2*(32+a3*(-79+a3*(54+a3*(-4+(-6+a3)*a3)))))*eps^2 ) /( (-2+a2+a3)^4*(-1+a2+a3)^4*m2^2 ) ;


*** Lower a1 only, for a1 = a2 = 1 and a3 = 2.
    id F( 1,1,2, 0, m2?, m2? ) = F(0,1,2,0,m2,m2)/(2*m2^2);
*** Lower a1 only, for a1 = a3 = 1 and a2 = 2.
    id F( 1,2,1, 0, m2?, m2? ) = F(0,2,1,0,m2,m2)/(2*m2^2);
*** Lower a1 only, for a1 = 1 and nonzero a2+a3 different from 3.
    id F( 1, a2?pos_, a3?pos_, 0, m2?, m2? ) = -F(0,a2,a3,0,m2,m2)*((1/((-3+a2+a3)^4*m2^2))*((-2+a2)*(-2+a3)*(-3+a2+a3)^3+(-3+a2+a3)^2*(-8+a2^2*(-1+a3)-(-7+a3)*a3+a2*(7+(-7+a3)*a3))*eps+(-3+a2+a3)*(25+a2^3*(-1+a3)+a2^2*(-1+a3)*(-9+2*a3)-a3*(29+(-9+a3)*a3)+a2*(-29+a3*(37+(-11+a3)*a3)))*eps^2-(8*(-2+a2)*(-2+a3)-4*(a2*(-1+a3)-a3)*(-3+a2+a3)+2*(-1+a2)*(-1+a3)*(-3+a2+a3)^2-(-1+a2)*(-1+a3)*(-3+a2+a3)^3)*eps^3));

    .sort
#endprocedure


*** Factor the two-propagator vacuum integral into F(a1,m1)*F(a2,m2) and apply one-loop IBP.
#procedure OneLoopRecursion
    id F(a1?, a2?, 0, m1?, m2?, m3?) = F(a1, m1)*F(a2, m2);
    id F(a1?, 0, a3?, m1?, m2?, m3?) = F(a1, m1)*F(a3, m3);
    id F(0, a2?, a3?, m1?, m2?, m3?) = F(a2, m2)*F(a3, m3);
*** Scaleless integrals vanish.
    id F(a1?, 0) = 0;
    .sort

*** One-loop IBP. The integer n1 runs downward from N to 2.
    #do n = 0,{'N'-2}
        id F({'N'-'n'}, m1?) = (D-2*{'N'-'n'-1})*F({'N'-'n'-1}, m1)/(2*{'N'-'n'-1}*m1^2);
        .sort
    #enddo
#endprocedure



#procedure MasterIntegral    
    id D = 4-2*eps;
    id F(1, m1?) = F1Eps1minus(m1)*inveps + F1Eps0(m1) + F1Eps1plus(m1)*eps ;

    id F(1, 1, 1, 0, m2?, 0) = F010Eps2(m2)*inveps^2 + F010Eps1(m2)*inveps + F010Eps0(m2) ;
    
    id F(1, 1, 1, m1?, m2?, 0) = F110Eps2(m1,m2)*inveps^2 + F110Eps1(m1,m2)*inveps + F110Eps0(m1,m2);

*    id F(1, 1, 1, m1?, m2?, m3?) = F111Case1Eps2(m1,m2,m3)*inveps^2 + F111Case1Eps1(m1,m2,m3)*inveps + F111Case1Eps0(m1,m2,m3);
    id F(1, 1, 1, m1?, m2?, m3?) = F111Case2Eps2(m1,m2,m3)*inveps^2 + F111Case2Eps1(m1,m2,m3)*inveps + F111Case2Eps0(m1,m2,m3);
    repeat;
        id inveps*eps=1;
    endrepeat;
    id eps=0;
#endprocedure














