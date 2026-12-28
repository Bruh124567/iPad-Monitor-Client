import ast, sys
g = []; off = False; ptr = []
for l in open(sys.argv[1]):
    if l.startswith('OFF'): off = True
    if l.startswith('PTR'):
        assert not off, 'pointer sent while off'; ptr.append(ast.literal_eval(l.split(' ', 2)[2]))
    if not l.startswith('TOUCH'): continue
    assert not off, 'touch sent while off'
    c = ast.literal_eval(l.split(' ', 2)[2]); assert len(c) == 1
    if c[0][1] == 0: g.append([])
    g[-1].append(c[0])
near = lambda c, x, y: abs(c[2] - x) < .02 and abs(c[3] - y) < .02
print([ (len(x), x[0], x[-1]) for x in g])
assert off and len(g) == 3, 'gestures: %d' % len(g)
assert near(g[0][0], .5, .5) and g[0][-1][1] == 2
assert near(g[1][0], .25, .25) and near(g[1][-1], .75, .75) and len(g[1]) > 4
assert near(g[2][0], .97, .08) and g[2][-1][1] == 2
b = [x[4] for x in ptr]
b = [x for i, x in enumerate(b) if i == 0 or x != b[i-1]]
print('buttons', b, 'dx', sum(x[0] for x in ptr), 'dy', sum(x[1] for x in ptr))
assert b == [1, 0, 2, 0, 1, 0, 1, 0] and sum(x[0] for x in ptr) > 1200
print('VERIFIED')
