INCH = 25.4;

function flat_to_flat(d, N=6) = d/cos(180/N);

// https://openscadsnippetpad.blogspot.com/2017/05/linear-interpolation-lerp.html
function lerp(start, end, bias) = (end * bias + start * (1 - bias));

function kv_lookup(k, table) = table[search([k], table)[0]][1];
