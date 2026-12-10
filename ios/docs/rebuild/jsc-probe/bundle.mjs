// Turn the five shared ES modules into one classic script for JSContext (which has no public module loader).
import { readFileSync, writeFileSync } from 'node:fs';
const [repo, out] = process.argv.slice(2);
const order = ['rules.js', 'copy.js', 'safety.js', 'bounds.js', 'where.js'];
let js = 'var SB = {};\n';
for (const f of order) {
  let src = readFileSync(`${repo}/web/js/${f}`, 'utf8');
  const names = [];
  src = src.replace(/^import \{([^}]*)\} from '\.\/([a-z]+\.js)';$/gm, (_, list, from) => `const {${list}} = SB['${from}'];`);
  src = src.replace(/^export (const|function|let|class) ([A-Za-z_$][\w$]*)/gm, (_, kw, name) => { names.push(name); return `${kw} ${name}`; });
  if (/^\s*(export|import)\b/m.test(src)) throw new Error(`unhandled module syntax in ${f}`);
  js += `SB['${f}'] = (function(){\n${src}\nreturn { ${names.join(', ')} };\n})();\n`;
}
writeFileSync(out, js);
console.log(out, js.length, 'chars');
