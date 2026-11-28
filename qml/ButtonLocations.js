.pragma library

// Centres in the 520 × 300 coordinate system of the Vader 4 Pro artwork.
var frontLeft = [[10,150,26],[14,159,92],[6,215,64],[0,209,134],[3,188,154],[1,230,154],[2,209,175],[15,309,154]]
var frontRight = [[11,370,26],[8,360,63],[7,333,90],[5,386,90],[4,360,116],[9,305,64],[17,419,154],[16,394,175]]
var rearLeft = [[13,147,40],[19,181,159],[21,219,154]]
var rearRight = [[12,373,40],[18,339,159],[20,301,154]]
function isRear(id) { return id===12 || id===13 || (id>=18 && id<=21) }
