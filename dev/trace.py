"""Copies the 4v4 plugin to a scratch folder with a call counter in every function of its match_seats.gd."""
import re, shutil, sys
src, dst = sys.argv[1:3]
shutil.rmtree(dst, ignore_errors=True); shutil.copytree(src, dst)
p = dst + '/match_seats.gd'; s = open(p).read()
s = re.sub(r'^(static func (\w+)\([^\n]*:\n)', lambda m: m[1] + '\tcalls["%s"] = calls.get("%s", 0) + 1\n' % (m[2], m[2]), s, flags=re.M)
open(p, 'w').write(s.replace('static var real ', 'static var calls := {}\nstatic var real ', 1))
