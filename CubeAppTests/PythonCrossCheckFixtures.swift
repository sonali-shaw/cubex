import Foundation

// Cross-language verification fixtures: each entry is an explicit move
// sequence run through the REAL cube.py (not something regenerated in
// Swift, since Swift's RNG wouldn't match Python's), with the resulting
// get_str_state() captured directly from that run. If cube.py's move
// semantics ever change, regenerate via:
//
//   cd cube2025 && python3 -c "
//   import random, cube as cube_module
//   random.seed(12345)
//   for i in range(15):
//       c = cube_module.Cube()
//       n = random.choice([1, 5, 10, 20, 40, 80])
//       moves = c.scramble(n)
//       print(moves, c.get_str_state())
//   "
let pythonCrossCheckFixtures: [(moves: [String], expectedState: String)] = [
    (moves: ["f+", "b+", "b2", "r+", "r2", "t-", "l2", "b2", "l+", "t-", "r2", "p2", "l2", "p2", "l2", "b2", "f2", "p-", "t-", "p-"], expectedState: "gbyrwwyrb bowwgywgr gbboboygr ogoyybwwo yrwborryo gwroryggb"),
    (moves: ["l-", "r+", "f2", "r+", "b-"], expectedState: "rwwrwybbb ggbggbrwy gggbbbwyo yyowyoggb worworyrr oooorrwyy"),
    (moves: ["f+", "t2", "b-", "f+", "p-", "t-", "f+", "f+", "l2", "l2"], expectedState: "ywbywbbbb wyorgorwo rwyrbgryg oggwygwyg oobgorgoy wowbrrybr"),
    (moves: ["l+", "t-", "l+", "l2", "t+", "r-", "p-", "b-", "f-", "r-"], expectedState: "gowwwyowr bgrrgowwy oorbbrbww boobyyogg yywyogybg ggyrrbrrb"),
    (moves: ["p+"], expectedState: "wwwwwwwww oggoggogg bbrbbrbbr yyyyyyyyy bbboooooo rrrrrrggg"),
    (moves: ["p2", "l2", "r2", "t-", "p-"], expectedState: "ggbywyywy oywogbogb ywrgbrgbo bwwbyygww ggwroorro rrrorobby"),
    (moves: ["f-", "l2", "b+", "f+", "l-"], expectedState: "yyyrwwrww booggyooy rbbbbbbww yywyyrrbg ooogooggg brrwrgwrg"),
    (moves: ["b2", "p2", "b-", "l2", "t+"], expectedState: "bbbywwwgg bwwggbggg wwgbbgyyy yyyyywbbw rrrooroor rroorooro"),
    (moves: ["f+", "f-", "f-", "t2", "f2", "t+", "l2", "f+", "b2", "r+"], expectedState: "rygywgyyb gggrgobbb worwbwobw gbybywbwo ooyrogwgo rryrrywor"),
    (moves: ["p-", "l+", "p+", "f-", "f+", "p+", "b-", "t-", "p2", "r+", "b2", "l+", "p2", "l-", "f2", "p+", "l2", "b-", "r-", "r+", "l2", "l2", "b+", "l-", "p2", "f2", "p-", "f+", "l-", "f+", "p+", "l2", "l+", "r2", "p-", "t+", "f2", "t2", "t-", "l2", "r-", "l2", "f+", "b2", "b-", "l2", "t+", "l2", "l2", "p-", "r-", "t-", "p-", "t-", "b-", "l+", "f2", "t2", "r+", "r+", "l-", "p-", "r-", "b-", "b+", "l-", "p2", "p-", "f-", "r2", "t-", "f-", "b2", "p-", "p2", "l+", "f2", "l-", "b2", "f-"], expectedState: "rbyywwrrb ywygggwyw bboobrobw gwogyobyb grwgoygwr gbyrrooor"),
    (moves: ["t2", "b2", "t+", "b+", "t2", "r2", "b+", "p+", "p+", "f-"], expectedState: "gywbwwbww gwrbgoygo rybrbgrbw yyyyywggb ooooorybb wggrrrroo"),
    (moves: ["t2", "f+", "r-", "b2", "l-", "f+", "f2", "f+", "l+", "r+"], expectedState: "wwrwwrgyb bbrggrooo ggggbbrbb wwwyyyywb ooooooggy yrwyrrybr"),
    (moves: ["p+", "l2", "r2", "b2", "r+", "b+", "b-", "t+", "f2", "b+", "b2", "f-", "t-", "r+", "l2", "f2", "l-", "b+", "r-", "b-"], expectedState: "ooorwbggg ywwrggygr wygwbwybb yyroyyrbo bbrrooggb wwoyrrbow"),
    (moves: ["r+", "f+", "l-", "l+", "p-", "f-", "b-", "t+", "b-", "f-", "r-", "l+", "p+", "l-", "r+", "r2", "p2", "b2", "l2", "b+"], expectedState: "rrbowygwb wyywgbbwo orwobrorw gygyybbor obrgowgbw yoygrgygr"),
    (moves: ["f2"], expectedState: "wwwwwwwww ggbggbggb gbbgbbgbb yyyyyyyyy oooooorrr ooorrrrrr"),
]
