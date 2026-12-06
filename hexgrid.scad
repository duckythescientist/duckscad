use <util.scad>


/*
    Make a grid of hexagons that scale as-needed in the x-direction
    and center intelligently in the y-direction.

    Good for mesh vents and panels that warp less when printed. 

    example: hexgrid([40, 30, 1], 5, 1, "max");

    box: 3D list
    d: diameter of holes, flat-to-flat
    t: hole wall thickness
    type: one of "fixed", "min", "max"
        fixed: preserve hole size, (wall thickness is at least t)
        min: hole is no smaller than d, wall thickness is t
        max: hole is no bigger than d, wall thickness is t
*/
module hexgrid(box, d, t, type="fixed") {
    _delta_x = t + d;
    if (type == "fixed") {
        n_x = floor(box.x / _delta_x);
        delta_x = box.x / n_x;
        _hexgrid(box, n_x, delta_x, d);
    }
    else if (type == "min") {
        n_x = floor(box.x / _delta_x);
        delta_x = box.x / n_x;
        hole_d = delta_x - t;
        _hexgrid(box, n_x, delta_x, hole_d);
    }
    else if (type == "max") {
        n_x = ceil(box.x / _delta_x);
        delta_x = box.x / n_x;
        hole_d = delta_x - t;
        _hexgrid(box, n_x, delta_x, hole_d);
    }
}

module _hexgrid(box, n_x, delta_x, hole_d) {
    actual_wall_t = delta_x - hole_d;
    echo(actual_wall_t=actual_wall_t);
    echo(hole_d=hole_d);

    delta_y = delta_x * sin(60);
    n_y = ceil(box.y / delta_y);
    echo(n_x=n_x, n_y=n_y);
    total_y = n_y * delta_y;
    offs_y = ((n_y) * delta_y - box.y) / 2;
    should_skip_y = box.y - (n_y - 1) * delta_y < 0.33 * delta_y;
    echo(should_skip_y=should_skip_y);
    skip_y = should_skip_y ? 1 : 0;
    intersection() {
        union() {
            translate([0, -offs_y, 0])
                for(x = [0:n_x]) {
                    for(y = [skip_y:n_y - skip_y]) {
                        shift_x = y % 2 ? 0 : 0.5;
                        translate([(x + shift_x) * delta_x, y * delta_y, 0])
                            rotate([0, 0, 30])
                                cylinder(d=flat_to_flat(hole_d), h=box.z, $fn=6);
                    }
                }
        }
        cube(box);
    }
}




// // Testing...
// theta = $t * 360;
// y = 35 + (12 * cos(theta));
// x = 30 + (12 * sin(theta));
// echo(t=$t);
// // x = 22;
// // y = 35;
// color("grey") cube([x, y, 0.1]);
// hexgrid([x, y, 1], 5, 1, "max");
