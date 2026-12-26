// Prosty generator plików Word (.docx) z tekstu: jedna linia = jeden akapit
// Logotypy do wyboru przy tworzeniu zajęć
const LOGOS = {
  fep: 'FEP – Fundusze Europejskie dla Pomorza',
  fio: 'FIO – NOWE FIO',
  rop: 'ROP – Organizacje Poradnicze',
  proo: 'PROO',
  beflow: 'Fundacja BeFlow'
};
const logoSrc = (key) => (Object.prototype.hasOwnProperty.call(LOGOS, key) ? `img/logotypy/${key}.png` : null);

// image (opcjonalnie): { bytes: Uint8Array z PNG, key: nazwa logotypu }
function makeDocx(text, image) {
  const enc = new TextEncoder();
  const x = (s) => s.replace(/[\u0000-\u0008\u000b\u000c\u000e-\u001f]/g, '').replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;');
  const run = (s, bold) => `<w:r>${bold ? '<w:rPr><w:b/></w:rPr>' : ''}<w:t xml:space="preserve">${x(s)}</w:t></w:r>`;
  let drawings = 0;
  const para = (line) => {
    if (line === '\f') return '<w:p><w:r><w:br w:type="page"/></w:r></w:p>';
    if (line === '\u0002') return image ? drawing.replace('<wp:docPr id="1"', `<wp:docPr id="${++drawings + 1}"`) : '';
    const heading = /^[^a-ząćęłńóśźż]{6,}$/.test(line) || /^(\d\. |Oświadczenie końcowe$)/.test(line);
    const label = line.match(/^(Projekt|Zajęcia|Termin i miejsce|Finansowanie|Imię i nazwisko|Adres zamieszkania|Adres|E-mail|Telefon|Instytucja): (.*)$/);
    return `<w:p><w:pPr><w:spacing w:after="120"/></w:pPr>${label ? run(label[1] + ': ', true) + run(label[2]) : run(line, heading)}</w:p>`;
  };
  let drawing = '';
  if (image) {
    const dim = new DataView(image.bytes.buffer, image.bytes.byteOffset);
    const cx = image.key === 'beflow' ? 2520000 : 6120000;   // szerokość w EMU (7 lub 17 cm)
    const cy = Math.round(cx * dim.getUint32(20) / dim.getUint32(16));
    drawing = `<w:p><w:pPr><w:spacing w:before="360"/><w:jc w:val="center"/></w:pPr><w:r><w:drawing><wp:inline><wp:extent cx="${cx}" cy="${cy}"/><wp:docPr id="1" name="logotyp"/><a:graphic xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main"><a:graphicData uri="http://schemas.openxmlformats.org/drawingml/2006/picture"><pic:pic xmlns:pic="http://schemas.openxmlformats.org/drawingml/2006/picture"><pic:nvPicPr><pic:cNvPr id="1" name="logotyp.png"/><pic:cNvPicPr/></pic:nvPicPr><pic:blipFill><a:blip r:embed="rId1"/><a:stretch><a:fillRect/></a:stretch></pic:blipFill><pic:spPr><a:xfrm><a:off x="0" y="0"/><a:ext cx="${cx}" cy="${cy}"/></a:xfrm><a:prstGeom prst="rect"><a:avLst/></a:prstGeom></pic:spPr></pic:pic></a:graphicData></a:graphic></wp:inline></w:drawing></w:r></w:p>`;
  }
  const head = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>';
  const files = [
    ['[Content_Types].xml', `${head}<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Default Extension="xml" ContentType="application/xml"/><Default Extension="png" ContentType="image/png"/><Override PartName="/word/document.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/></Types>`],
    ['_rels/.rels', `${head}<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="word/document.xml"/></Relationships>`],
    ['word/document.xml', `${head}<w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships" xmlns:wp="http://schemas.openxmlformats.org/drawingml/2006/wordprocessingDrawing"><w:body>${text.split('\n').map(para).join('')}${text.includes('\u0002') ? '' : drawing}<w:sectPr><w:pgSz w:w="11906" w:h="16838"/><w:pgMar w:top="1134" w:right="1134" w:bottom="1134" w:left="1134"/></w:sectPr></w:body></w:document>`]
  ];
  if (image) {
    files.push(['word/_rels/document.xml.rels', `${head}<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/image" Target="media/logo.png"/></Relationships>`]);
    files.push(['word/media/logo.png', image.bytes]);
  }
  // archiwum ZIP bez kompresji
  const crc = (b) => { let c = -1; for (const v of b) { c ^= v; for (let i = 0; i < 8; i++) c = (c >>> 1) ^ (0xEDB88320 & -(c & 1)); } return (c ^ -1) >>> 0; };
  const le = (n, len) => Array.from({ length: len }, (_, i) => (n >>> (8 * i)) & 255);
  const local = [], central = [];
  let offset = 0;
  for (const [name, body] of files) {
    const n = enc.encode(name), d = typeof body === 'string' ? enc.encode(body) : body;
    const common = [...le(20, 2), ...le(0, 2), ...le(0, 2), ...le(0, 2), ...le(33, 2), ...le(crc(d), 4), ...le(d.length, 4), ...le(d.length, 4), ...le(n.length, 2), ...le(0, 2)];
    local.push(new Uint8Array([...le(0x04034b50, 4), ...common]), n, d);
    central.push(new Uint8Array([...le(0x02014b50, 4), ...le(20, 2), ...common, ...le(0, 2), ...le(0, 2), ...le(0, 2), ...le(0, 4), ...le(offset, 4)]), n);
    offset += 30 + n.length + d.length;
  }
  const size = central.reduce((a, p) => a + p.length, 0);
  const end = new Uint8Array([...le(0x06054b50, 4), ...le(0, 4), ...le(files.length, 2), ...le(files.length, 2), ...le(size, 4), ...le(offset, 4), ...le(0, 2)]);
  const all = [...local, ...central, end];
  const out = new Uint8Array(all.reduce((a, p) => a + p.length, 0));
  all.reduce((pos, p) => { out.set(p, pos); return pos + p.length; }, 0);
  return out;
}
async function saveDocx(name, text, logo) {
  let image = null;
  const src = logoSrc(logo);
  if (src) {
    try {
      const res = await fetch(src);
      if (res.ok) image = { bytes: new Uint8Array(await res.arrayBuffer()), key: logo };
    } catch (e) { /* plik powstanie bez logotypu */ }
  }
  const a = document.createElement('a');
  a.href = URL.createObjectURL(new Blob([makeDocx(text, image)], { type: 'application/vnd.openxmlformats-officedocument.wordprocessingml.document' }));
  a.download = name;
  document.body.append(a); a.click(); a.remove();
}
