# Open mathematical questions for the project owner

## 1. Meaning of addition in A₆₄ + g = C

Original statement: A is a temporal assignment, g incoming data, C transformation; 64 is a bit width. The unresolved question is whether + means integer addition, bitwise composition, ordered concatenation, or another owner-defined relation.

Minimal discriminator: let A=0x01 and g=0x01. Integer addition gives C=0x02; bitwise XOR gives C=0x00; concatenation gives a wider ordered value. These alternatives create different representation identities and collision/overflow behavior. Is the operation reversible, and what happens at the 64-bit boundary?

## 2. Meaning of C₃₂₊₃₂ and multiplication in C₃₂₊₃₂ + S × T₆₄ = E

Original statement: C is shown as two 32-bit regions; S is transformed result; T is output computation; E is selected logical output. Does 32+32 mean concatenating two fields, independently operating on them, or arithmetic addition? Does × multiply integer values, compose routes, bind S to T, or express another relation?

Minimal discriminator: choose halves C_hi=1,C_lo=1, S=2,T=3. Concatenated C is 0x0000000100000001; integer + S×T yields 0x0000000100000007 modulo 64 bits. Treating C₃₂₊₃₂ as arithmetic 1+1 before adding 6 yields 8. Outputs differ sharply. Which domain, overflow, and result ordering are intended?

## 3. Direction symbol semantics

The encodings are fixed: Up 1, Right 01, Diagonal 010, Back 10, Line 0100, Double line 1010. What state is moved, in which topology, and how is a destination interpreted? The current bit-grid mapping is a provisional experiment. A one-cell move, tree traversal, route transition, or bitstream operation would yield different results.

## 4. Temporal assignment

Does time assign identity only, or does it actively affect the next route state? The ablation measured equal outputs for temporal routing, representation-ID-only decoding, and raw input on the same 256 labeled rows. Temporal routing added runtime but no task accuracy. What transition should use T for temporal computation?

## 5. Validity and success

What mathematical conditions make a candidate result valid before scoring? Exact match to accumulated labels is not independent correctness; a 100% train/validation route scored 0% on a held-out example. What should output represent when no route is valid, and how should contradictory observations remain explicit?

## 6. Persistence and evolution

Should rejected candidates retain full state and validation evidence indefinitely? Is a context branch a combination, or only a union? What relation defines a developed route as newly acquired capability rather than copying or routing? The current report preserves both mechanisms as distinct hypotheses.

All alternatives can be tested reversibly after the owner selects or clarifies their intended semantics. None has been permanently substituted for an original equation.
