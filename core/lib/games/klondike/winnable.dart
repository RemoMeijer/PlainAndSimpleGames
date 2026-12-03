import 'dart:convert';

import 'options.dart';

/// How many seeds the table checks for each draw count (docs/games/klondike.md §4, C6): seeds
/// below this for draw one, the next as many for draw three.
const winnableRange = 1 << 15;

/// The first seed at or after [position] in [draw]'s part of the table whose deal can be won
/// with that draw count, wrapping round to the part's start. Only [position] modulo
/// [winnableRange] counts, so any deal number, or a random one, is a valid start. Walking on
/// from the previous game's seed + 1 meets every winnable deal once before any comes again.
int winnableSeed(DrawCount draw, int position) {
  final base = switch (draw) {
    DrawCount.one => 0,
    DrawCount.three => winnableRange,
  };
  for (var i = 0; i < winnableRange; i++) {
    final seed = base + (position + i) % winnableRange;
    if (_bits[seed >> 3] & (1 << (seed & 7)) != 0) return seed;
  }
  throw StateError('the winnable table has no deal for $draw');
}

/// One bit per seed, seed `s` at bit `s % 8` of byte `s ~/ 8`: set when the deal of `s` was
/// won by tool/winnable_deals.dart's search, with every card known, and the won game replayed
/// through [KlondikeRules]. A deal not marked may still be winnable; the search gave up.
final _bits = base64.decode(_table);

// The table starts here: tool/winnable_deals.dart writes it.
const _table =
    'v//+u3/n017//Y9/d/7//39o+uf///f7ff5ftv7/3f//X/9/v3//+nvu/+/v//7/z9//R/P/319//7Pf/z7b7/5/'
    '/39bv+LzT6t+7/e/71s++l/9/7dv/vv57vff/9fm97/P//N/3+zPjb/370f8p/fv/332+/+e+/99Xv3z/u3+3//z'
    'f2+93936//97++3dl9/bf/v3L/e/V/+P/z3l7Vv+v//+7/f/3zf/fvT+7vf9c+7x+7/+/9///8/Yr/3//v15b/v/'
    'W77///97/u/On37/97q+9///f/1v+/59V/+P9+//q/9t+//67//ve//73//Xu7/n//7dz4pe/5+5+7/v95bfv/v9'
    '5/U+6s3/td///332f/37b/7/793+9dvv3+5/9/zfvfv82y/9/7/vse983/55tWv///993b//2n3353/6ff+/9f57'
    '/+3fsu9//v/v7+99/d/P/+f/me+3++n/v/+X/ff1Wf73v7+j1u66//n9vvn3/b+H//etf979u/H/fz/rv/X5//vW'
    '932b3Of/u7r1P/3V7+/f/Xj57z/P/bd/uv/v6/2Pdjf3u36+vP//83+X+d/3u97f2Lv3n//7/+//r////3+///vv'
    '3r/fpf599+7v+7//v++93/////v32////+//7t93//t/t/+s//v/t/lq///7//9////9//3sz313/33/+//zt/0/'
    '//Tr/Z1+/b+9X/W7+87r3Pu/9VXc7v77v29PH/8/+rX/3t//v+f/7/vf9f3/vz/a/3j1d7y//7rt3/vEd/7a/X9b'
    'f/u/abuP/1u98/0/6/t/7df2/7+9/os/+v+/X//9vv6/79v//u273O//r//839//6/vv/3/55n/+9f9///+6rrtv'
    '89n7////76f//6/7+77b//+uWvf/X4v/f/vd6+tv98//2+P+f////3735bd/393e/692bv99963V+7///+9//9cc'
    '9/1//e/nb+9+/O0//vX+P6nn2//967/fv/9r//+/nf7/v/////Zvmnsu81b5/+3+6/39e3vP7//2355/9u3//a7/'
    '5AX/169L//o/32/f7u/52/2n/11+vv13/3Te///v29/tL0fzm1fve4/9vt2u7f/+///72WP/3j99/uf9/5//+S7T'
    '9//zb453/nh+Xfv7fb2y3/v//d//f7f6f336+//v/b+/z/8frvvf/33f/DW67X+l991//3//PvF3fq+//9L////7'
    '2fP95//3n/7/998//86X39d/cP37/+3//3th+//dPPZ/2/773eX//3/zx78///fP+6+1d8/6vf9//3//93+//b/e'
    '2/ct/F/3fvf+v/9t/pfr/79f//f329H/f/e88/fTN/////+939+H74/+/v///2/31uef/f85y+/+n/+/////u53/'
    'ffX/52pr9u/385ts/7Hvf9/efv/3/Oz7/65//79/3/unv/eX/V/T+979/z//+/m//Gf793/9f+/ftR//3//f/vf7'
    'v//f/Wf/eK+68/fuTf//tvWvIdX7//r13/99H5//+5X///ff31O//7/7//auP/z/8P7ff/++///+v///9+37/3/v'
    '5d2qPd//dfu7ovfX/rmt+Fv3/0+f9p/rdi2r+9vr2y3u/vb97vz/+92f//tf+/v+d3q/9v+d/+/+//7u/9lf6c/z'
    'u++//f+/773+91/7M7M7/v/////6nds///vF+7/X3vv9/kut/Xz/f89+vPf//nv9/2/6f5/1f3/f+97364/M9+//'
    '/e9t//+r3vv3bv3/3N+9N11ufvdh/z79+//dd9n+9f/fd7v//N9x73b////5/95/f/W+//f3vvTjvPr//db/v+7f'
    '++73v/f/65+v9/O1/Kf2P/b77//+9b1/p3+/f2Y///ze39+/k/u///3/P/5//f3/u3l///9fvs7+v3/v/3f/3Z7/'
    'X+/9ts/P7/t9H3+b//H+K//3f73P2Xb3z/tr53f5fre/6fS8v79+5f2vfKTy/+fNj4f9b+sdf/7+/v/5fP3f/vf2'
    '72/3e/P9/tfT/ee7r/f92/7e+/v91/+//+/+7/7q7P//+3+19v/z//+/wv9f/099f+v7/ffP5///2f3n/vWv//7/'
    '//+77//t/5v1//ta3/z/7//71t//d5/9en+/+fz+55n/vf73v346/8+/1f//f7////feb/73e+////v9Nv5v/nP6'
    '9ebrz+vvsf+5v/aM9f8/7Dn///tv/f//2ud//nuu3z/52///u6l/ub+//+1+//eun5vv+/f26brP37/9f7e/v597'
    'u3/b//tTw75/r//7+3z73e7Z9//+r/oc///v//3ff7////tteu+8+tp/9/19Hd/3/zs7b///tv3/3/83/+3eGq/f'
    'rf/7/7/rfn/779/u//98//p/43+/v/v/97/7t27rt9t+/9/3z3+/3n//vb39v9/Xzv9/+3v7/333//vrb8f+///3'
    '79v7/PX9678/+/f7vr4j6f5TP+v+7/fz3/3/v//++fvrd35//9/G5//97fvTd9+0X/W/7/+7/i1+a63Vveena3Wq'
    '6/z7/b8/+O3fW/979vfvPv/76//v7t/v9//7zu/3d/f/dvr/tL1//+/9e+fv7/n+e2//btf+//+n7////v3+7933'
    '/75vf/9f+3fb739/2+///s/n///++v/fy+q///v2/8O/+PfV/+v9+c0/+d/6n//3ff92//8f8/e88vfjv3/9v+u/'
    '3/3v771f9zn+e9/ru/f//+y/7n9/f3vv//3vn+tOb9/+b//3/3/3fr+/9t/fvN/csv/77bf/7/6533/1u99f//v3'
    '7Hf9////+f//P+9vv///7v/3Ov/4Gf2+3+////37v+9X99H3/v//9b/5+/d///L//sz97tr7L/f/X//731976+f3'
    '//fnfn/ofv+Wr93+Xc+//v5mbd//3//+9//z6u3n9t33vZ//9/837v/2+/+e396/+/+9j/+/vf6mc/25P+7l+unu'
    '//p3//Tvf/////+1dTf/n/9f3/3fuvn/3f+d1nfnu9/v///7N7//////d/2/u//P1f/Pv///8Xz1//use82+fvf/'
    '/v3z7/7/j/79f+s+/+Z62P//vvvfb33fi/v+yd39nXbf/vxk9393//X/2/9++vndz/f/b2//+//fX+//u33++/7+'
    'fCo77tv+/5z//73///P6P1/7/z3unjl7W173/f///bu//7M3///f/33//O/89P/n7/////bfdbv9n+u//69/3+3/'
    '73//3f++32/+u//q9fu37f/1r3f/8f91////P/33W/e//f2+X/1/af/u/f8/+ffvfWx9vz//6+f/T/3Nzb/V/e9b'
    'f/33/+933//v/835632+j/vN++/3//779b7/v/////+8X+7//b/fXu/d/f4t8fu31/l/8L9+/294/9O7f/3PZ//9'
    '/75/v/+fXf/+/7+3f9+37tr+v/bO/c88fxl8/Xf////2/70f7//+///kP//T9t/3u7///vHv773x7/7+9/9z7v/v'
    '/+9vbP/5vf/ZP/nV+b//57+33f2cHvz7+772vvb/W785/v3+dn///52f3Ku+f77v9+ft/x//9f99/c/Z9fX+///f'
    'e9+7L//+n/P7/V9Xe7z/1X/ef/ft3bzz+P//36Vbf/37+4X0/ufv/n/+/c9f7//3/+tvf97V7/fXf/d//3vv/u/u'
    '8872bNv2/9/+7/f13/X+X9////f/7t/rvP/2e7//bf//3/X/f//7r7PW/33D7/n+/vj+/vbn/vf1/X8n/7/+v+9/'
    'vz3vP37vX+2z6/+Pv7/R/en/138ff//5axcvnb/auf3/+9/f9X1//3vf7rb9+3/95/+/fZR/39/9//73+79957T/'
    '9v8/rv3/19zvftzfP/v//zv/lvt/+ur3+/+///3/+v+trZ+buXn77/3+vnvfPf/1r47fp4//3/3tnz//d///3u35'
    '/7v//41z91r7+f75////W+//2/u/b33f/v/9/39XfK+v/96fX/3//vb9nfy//+3tbu998///t4/9e8/43bX7vj//'
    '7/v2xR/7n9/P2f//t/98//78vfv//v+3b///r/9y/q39/3f/vv/////fOO375/b/9v/d/vuf//v+/9+/t9fdf/n/'
    '/6+23/u9vv8+7/92O+r////9v79919+v79+vzb//7//bv3z//f/f7dc1Hbvy79/9v3+3k9iv+9W6/t/9336+d/12'
    'zv/f/t9Xm7n///739/f6///8Xd//O//U/t7+9///9//f//4f37t/33vfz7f///N/X3v7/v/fc9+/br3+7e3tt//z'
    'n///1v7v96+3u/+/df+7/Penu/u/5tz+3n73/f/X////X9Gd//+////v9536fz///P33pv/f/d/v6w/3//f+/9+/'
    '9/PfvbK/63PPOpf+8+967z/+/771//t9//ffv3v8X/9+3f3RLb9etr+7p/7/7//fL35//+P/tt///+3/x/nb//b3'
    '3/f/33j////7fn3//ufb/9/v9/u//PWdf/d///7tr/v7/f1/+v/32/ff19//fT/e/Xt///T//5/+227/3//b/3/W'
    'P2n///f3/1/9+vfffbv//9d9/7dPk/9f/6//93/59Of26/39/m3/Xef73v76+3///7vvbP+t9+v85233v9vz/9vX'
    '//3l/97vs76X7/tH3p77vfyZ/3RZ13q3+f/r/27uN/8v+/3vv97//+13n/+v6lP7u///2v/Nr/v7s7///a/39fvz'
    'v9/+/5e//3v///7/O96nn+352f9b/+//795//te3V73T/bX//78/96rf7XdYv3/+39f/37+zX//59vf3r3P/7dX/'
    '6/d/bre/a95/6//f+9/m93nm/P3v1/e5+///bv/+97/v/////f7ib9z+1/f9vd69n3v+//3/33qvn/P+/tf/2/33'
    '/7ut+/fe76/9+K7b8/f7+7+L9zv7/3/2+//2+3r/m/+/3vv73z3/d/+/H/rcn3d/7OV3/f93/uv/7v37+/+1++fr'
    '3v+/ZPfb9/d5v7r/6/f/Wb/99/3c+H7++v3/3/93v//xt/+X22vfP//rvf/e/+w/7/1t1ff/25/xb/r/v77+WGe/'
    '3/7lfulYzPP7vv+2+//L4X/937/9l3ebu/d//Or/0/v//8/9f89v/u///f587//c/b9+/7f9u3b8/73+3/77tfn3'
    '38KfP7f9f9/7/7vb7/vvr/79tX77///2b3//+df6t3+z+7f8/3+8v963P/XbW5HT//77l9//dt//f95///17fv6/'
    'fdM+3f1//9/95q9f/l2+97c/j/2+f/3/f18/s1f9+f9X4vv20//h/47/3f1D/+/r335X/f+799ifnfu///u39/9e'
    '94tJ/f/vs/v3er/v5lbf////7/P///te+Tdbffb/7dv/83/3/n3/7/9//Pfe0/nz/y6/73+1//93T+P9/5ff/3uf'
    '/V9f+n7mj9b9dP+L+refyO9972dP+++/b4vdf+03fvvNrw//XR7V//D+/Z6XfZPt76tv2/9/OXfd38+8/+/f7xv9'
    'dmT/dufXvRnMi9n79/h61d2XvH8Lz7vsfr/7utuJbTw+/ru6ti5+/9O6z1/21Ne709/+RbdWP7f+97t7vTy35m6/'
    '3+v3/e1/67Vevv/9Z/906uj9/q23zX////uf+ff1Hz3/p9uX+fz/bb95Pz+3/qvL/W7t7u9df/T3f/f54Xr/8r/r'
    '99v+f+v3h/PRW2t78b3vvn/rN9ti/z8f76tHTT//1d6X/6f//v//e291fv31W+n5/fa/3/+fd1u71n/v/3O+8n//'
    '+4P7f///tK//vOt79+d3fv7/fevd/39O78/n3H/H3Tvrd6qR/58/P/319u/WFvvvb43/OT/c+8r3v7/O33fzH/ns'
    '3//+/P/936/4+/p/h/jf737PJmf7rf/+o9fW3t/291//by9v+d8/5x/79f9tnd/d6z07vvv86u75/+33T3pf/z/+'
    'fX/u25/b/+1de+T3v3+383+69D+939Hv93G/mv56/uf/f/mVR76f9d7//92V1+v13++3/1+3/Y1pi/+94r3rf/98'
    'u73+2ljb399x37n//qml71/e7/vp//G39n+133/XW/5kXdf/zXPv/6y+/f69x//v9+2/99a1y9t9/Pv2nL34vvv/'
    '9656vO7+v3/9Jrv//969+z6108ind3u3n7n/a/i/L1jk25nqWz19rPxzzf/t//7W/3f2/03f//Xuf/ndf/uz+x//'
    '16//z//1v82+9ot3TreZc87Xfh1b5bu/jF4nfLncXl/3nrfdd7s+55njW+t//db67v+9PJ9d/fc/W/Tez9e3fc3h'
    '/XOP17sZOr5P/O9T/73P//f//5v7f2Zd/Lf/6X+89vdf3v259t372vOsr3uoc/zfH58/X94+/v9t9/1//P28/U9V'
    '//7v7//9KY/XHf5/f6/9/16vdp/8/1z+25an79b5T399/t/Rv5//6/dtrn8df72b/f0v+97t4977P7RP+um2fUmt'
    '//Hzu//s9Zmv+1///9P/v////9f/l6//Od9Zu+a/vP/d9t7+6f1nz9L37XT/cdNTHvfvvTf8e9v5v9Ha1P2uv5v/'
    '5/3z7/mx9pve//ZL/7y7/b7/P7tld//3/13f7Fv/v/896er/t9j/+70/ffqt/7//3t23fJ///y//w/+fbf19f6+b'
    'u917q9izk919qu6/1t/o/oXfW//96///X1fv/U11+3iu/oL9/p7v2/jOfXfnP//X1czie///P/9v573+3/8vW/t/'
    '+3/v+zznLf3t589qL9Wbxs/pT9m7rL+Odb/b/fff2f+5n36+575/9vvbHm+297uxfn93/9v///fTOf/v2dPvLv8P'
    '3673mbv/ebR9/7y7s/9776zdtd/p6/pd/refo9+fPnv5t7Ts7/xr/2/nUk7/vfj4Vu/zGz2u/59977s/v/f/pVj/'
    'LJ//v3fX++Yve6Sf9vvz9/78vd/+32//59H9/u2rZV/+7izfq7+Qi5+952j9/Y73+vW+1/7OvcfvMq9Uet/e6q/H'
    '/0+5t/78935/Tk979f+ba39309+8+NW1+a3uv30or929/2vsvd6Pp5vt9vZ7f3jl2f//9e7t/3n6+PfT//f/92vv'
    'Rzna/u9fm984//+vn+5en++2dz/ts5p/7/f/T83/2//fXnf+1u575ee1P+8fP3rNL17Hv/3vbTnys939v/9PI+/+'
    '30/9r5+3P+5/8fO937oS7r/3p9/2e391W+7Cvfb67f7//N/5e15Z7+u3el/p7d99Vym/dx/J2d59f7Tt/5f/38vG'
    'q6/X93fP/y+9Y7lwbV/oi/951ud9av737yf3LS9ve17u1X+99/bv/46v8ti97vz7a//8/6/p10+/3z6/f3//D9l3'
    '6e//r393/9vf+P/fm3//vFk+9sfXX5/r9/r+7//77vr3//7bj35XP2vf///ff/vP8fnerr6d5nPX/n97m+/fe/tW'
    '9/y7f3+f+4x7/v7SfnqGLv93v/6+F9qel23+/++3m2Z+9/5+677Ot/a4+7r/evzWHO/Vs9+46/Pve+33+/vu81nu'
    'vO1/H1+h//6e27d8/+72zLP/zT/4/97v/R77f7Pvd/v9r7u5v+/y+/v6CN//u7/fk//XO7fvwfM/6/19/zH/Xs+S'
    '8bu93f/3/bv/L+93+dN9b33Uqv9++/+/eV/PGtt/a/c1+9au/lz2zfdd/b/f/X77679+Z/Noq14qFd//f/X/434v'
    'S8uv/7zipv938mb83/6v1/Ftj/Z/c7k8/b//9/lpRqv3dZv77++G//s////3Vbt753/zBl+vvnnxe/1dP/333/lr'
    'r/9/Ydp5P/tvv7R3dL/w/+979l9/dm3/7f//k9v9vT///vtvD/9f3/37f9f2p7/65b+Nfz8azrr+/7/90+7t3P6/'
    '//a37/3/1td8Zr8/33tf7759s9/qdb/zX/ldf393371z+54q8/T/H/30k9Zz7Xyr9/5v31zv93Ted/L3n379v9fu'
    '6Hj/rZ8+0f5b/9qpfrn7Pfcuf333rbdv7/i6///+/1n/3//36/79/3uzf783va/7z7n/+P3+1X/+t3/8ftOv/f7/'
    'z7tq/tJ/+9PdvP/l9/6v1vv/z3fvh3/XU99/Izm58/u/f28uXz33+dde6vckfrRt/fr1Xi1/y4Lk37/D6fN7X2b/'
    '9bNu9fnuH+ndtPfr/c//nX//9Pfv/7/7y3fZ3v3673fP9/f720k/+18/23/++/+a/vP14evhv3vui/9393f/9Hc5'
    '8r1w37/raDvrO+3/7T9v/N/D/1f3mf+//7mWnuvv3//X97J39v7/9PYn8t6v/zH61mdbX2PzfXv1z+Rz/s7b0/+6'
    '6kefi+s3V3u/+396/xXt9DDO///9/v//We+fv+94f3/53Wv6d6/Xfaz1f5fL7WzP7z79tv1nPvd/L3F9/y/1fafh'
    '6je3/7/7f8jr/2bC93P3dXf7yf/393b33//p+2fe/yf+93r+zNmp7/u6v//X+P9Pp/f/m7t/z/7z/m2//vdN2/+5'
    '//ndYDt//zy//d3+/P2W77d5/1N/tvb8/3nvfrKqyut+/9f69f19/f36fdn8/+v3u/t+zS4vVXk9uv74WP/8/fv/'
    '+u2k/9fz//nq8+/f+//X//zaHW3mezm9+/3/v/9V93+uZ2t/s/y2te7P56N//3Xfv3+/0dPbr2dwlO3X2f/+535b'
    'l+/7+eU13/P/X/bzX/+7vfc+Os7x/zu/zlr7z++W+xstyi/+vru7/f+vPU/vXu+8rP7v71/6z9e+/3Zdn+3vced3'
    'F9ev3/y9O/vNu8vX0X5fub29793/0+/51dp//FZxKVz6/rbG+P939e9Eb/+f/dfn0Pe8zPb1e+G/q+LclH//x99n'
    'vt/cLC5L96//9v+Wv/bT+7U/d73/X/aKve8/u///+f/+1+157X329tf/2/f+Kjn/9vX2U9pBd8u7G516/3v76+93'
    '/Lt/Pc/nef/v/7mS/7/9W931ef+1r+Y/n/v+/0/3ru3++/XTv/m9fzv/mtn7+p7f9/9+/3zXfvc/+cOf1un9k2/2'
    'b6u/t7/PJ+3/P+v9svn+L3+/Pb/g22/7X///yf99tR9/f/n907Z/++9/v1/7PNidfcD7f/d97+qv/++9/v/5/X5H'
    '//9sr3u9///3+9t/b3335nwP//7f/3rmvbXv+jf+/fztb+9f7/f9dRvN7HX+37f7/dffJq7e91H877/Xv335h7fd'
    '7zv95//Of/P/+3z//rLe33//+ed3f/Cvf5pTvv+3RNf7f/nv6f/c///rf/+/v//1v+rb73+nv619/fu7wt5//5/8'
    '/7f/7/sD559OvP3////7xHzv3//283fa+W/R/7v3vmV9u/j76b/z2y7z92o9w/0/X/97r1f3b235v3n8Nv//rzt/'
    '9+/3r7v/2fe3zt+q3qv//t7/Px+/P31r/qt4Pfvttn/2PP/393t3Hf+/+7m/z41vf7+931/7z+enzaX7977F3/o3'
    '8jKv//39v/uu///n/3w7/313tv+2qmnjPD///20///2X3/X1ut+7/bz+//+87f/3+/utpq/+7+7e3n2ff//H///+'
    'f2zrX3/XX3+enf7/88Wv88S//1t+/52/58OvbH7f7/P79u/Pc/r+3d/8R/t/5490u/r7//3ezuzm/Rvj79/x8D72'
    '+/61/vvv+++79+nf/D1/37/37/61f/5Mh/f2+3/vfF6v/83+/9/ez/n//93+/avd2di/X7tz32cS/cffZu2b87z3'
    '+bl/zWt2+/fr98/b///vb/7+ftj73v/f/h/630/u9r/v//vZ3t/9/3/v++fVv8/3Oz/M9//w+vhdd9019N3Uar/c'
    '//vr/p8L1Otuefd/35mM6s/sbv7/Xex3+tv7+ePV65NO335/X4aeP93//v3Vn05X+vr33P9tt/P143PLR+t7/9/1'
    '/px1N//X8nNf5fvrr7NW++3me3fnftzJ33f8/7npk7/9/5nd9/t+Hte1/P/ffpfmf7Ftvn/xtf313dnq7vx9+Zo/'
    '+G9o/ezffQea91//fs/3Zxv+xzb++3977erv9/r3L70zbP/129Ldt2/f//L7+9+7/9/TY6fy/7/6+/P/ju//b/D8'
    '/p0s1f/eXvuee7/vcvvu6/ef0/n9S1rf741hdHVvXN3+9nfp7oZ/582+l3j2/r/vP//5ePu325b9//sX/v++3n/1'
    'u02/vf+/9v+e69/3sS+724q0evvfeWe/98X+nP3/2/b/5tfn////23v2WJO793//fv+7r57/tv/f3rOXHdm+f/++'
    'm/4f93O/3v/97516JWvWo7Mf7Hfz//T+ve/OHva3d3vl6Nbv+PXd//f+n/2//Ppqf+/ftt7XXG1X3n3/elvvrz7f'
    '71a+tPL/NZ/3/6+6/v+Ru7rv/vt/P97Hf3m/5uv/r/+1Z//N397+eWNP5Pv73vv/3/O8//9vvX5/e//7Tua/v//t'
    'vnf68fri9/1rv97W+e3/v+8c/23+//v8//1Vdb/X748+//+64Ww1Zb5r/mXv8vduf+/+///98Lvvk3vff7/9zfn/'
    'r7H7957+ynfXv13evN7Dt/t/39Ftq/vv/cr9lHcv/Bnv7qX7/7//fp7999/unit/f+63v0/7/9zay+d9fu1/3vqv'
    '3b+f+9Lf/xpey1v9/zdb/4+a95n//P8m/76f6jP/3rc7v/3/fe3//6/z9buM/M733t0k9+23/1n/9/7/+7NepX/9'
    'P79v79/v/fvCf97T/s86b9+u//5dvbf7+m+SX9by+383+23z3//v/2/v///+r7++3/f+TzSY3+ve+/999ftt9/z3'
    '99n//7/zr8v2+Nrvy0u3f/eMHTq97vco+i5rX/JfsKz9f/L+vrT7H/uf978/765/cuvtztn2O/3W/d9rz579/9/V'
    'fbxX//l9me0=';
// The table ends here.
