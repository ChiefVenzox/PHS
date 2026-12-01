# PHS-Sync

The frames remain Up `1`, Right `01`, Diagonal `010`, Back `10`, Line `0100`, Double line `1010`. Their experimental grid offsets remain `(0,-1),(1,0),(1,1),(-1,0),(0,1),(-1,-1)` in that order. The input state is a rectangular bit grid, start coordinate and current bit; a legal step decodes one exact frame, moves within bounds and reads the destination bit. Invalid or boundary-crossing transitions yield no output for that route. Ordered route composition appends frames; a shared prefix state can be reused by multiple descendants at one grid observation.

An individual step costs one attempted primitive transition; a shared prefix computes it once per observation instead of once per descendant. The offsets are an unapproved geometric interpretation and have not been derived from the owner's frame bits. No original operator was redefined.
