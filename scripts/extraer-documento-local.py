"""Extractor OOXML local y acotado. stdin binario, stdout JSON; no red ni extracción a disco."""
import io
import json
import posixpath
import re
import sys
import zipfile
from xml.etree import ElementTree as ET

MAX_INPUT = 10_000_000
MAX_TOTAL = 30_000_000
MAX_PART = 8_000_000
MAX_MEMBERS = 512
MAX_ROWS = 500
MAX_CELLS = 10_000
MAX_TEXT = 500_000
W = '{http://schemas.openxmlformats.org/wordprocessingml/2006/main}'
S = '{http://schemas.openxmlformats.org/spreadsheetml/2006/main}'
R = '{http://schemas.openxmlformats.org/officeDocument/2006/relationships}'
P = '{http://schemas.openxmlformats.org/package/2006/relationships}'
CT = '{http://schemas.openxmlformats.org/package/2006/content-types}'

class Rejected(Exception):
    pass

def require(condition, code='FORMATO_NO_ADMITIDO'):
    if not condition:
        raise Rejected(code)

class Package:
    def __init__(self, raw, kind):
        require(raw.startswith(b'PK\x03\x04'))
        self.z = zipfile.ZipFile(io.BytesIO(raw))
        items = self.z.infolist()
        require(0 < len(items) <= MAX_MEMBERS, 'LIMITE_DOCUMENTAL')
        require(sum(i.file_size for i in items) <= MAX_TOTAL, 'LIMITE_DOCUMENTAL')
        self.names = set()
        self.folded = set()
        for i in items:
            n = i.filename
            parts = n.rstrip('/').split('/')
            require(n and not n.startswith('/') and '\\' not in n and ':' not in n and all(x not in ('', '.', '..') for x in parts), 'CONTENIDO_NO_ADMITIDO')
            require(n.casefold() not in self.folded and not i.flag_bits & 1, 'CONTENIDO_NO_ADMITIDO')
            require(i.compress_type in (zipfile.ZIP_STORED, zipfile.ZIP_DEFLATED) and i.file_size <= MAX_PART, 'LIMITE_DOCUMENTAL')
            require((i.external_attr >> 16) & 0o170000 != 0o120000, 'CONTENIDO_NO_ADMITIDO')
            self.folded.add(n.casefold()); self.names.add(n)
            low = n.lower()
            require(not any(x in low for x in ('vbaproject', 'activex/', 'embeddings/', 'externallinks/', 'customui/', 'oleobject', 'connections.xml')), 'CONTENIDO_NO_ADMITIDO')
        types = self.xml('[Content_Types].xml')
        expected = {'docx':('/word/document.xml','application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml'), 'xlsx':('/xl/workbook.xml','application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml')}[kind]
        overrides = [(x.get('PartName'),x.get('ContentType')) for x in types.findall(CT+'Override')]
        require(expected in overrides)
        require(not any('macroenabled' in str(t).lower() or 'vba' in str(t).lower() for _,t in overrides), 'CONTENIDO_NO_ADMITIDO')
        for n in sorted(self.names):
            if n.lower().endswith('.rels'):
                root = self.xml(n)
                for rel in root:
                    require(rel.get('TargetMode', 'Internal') == 'Internal', 'CONTENIDO_NO_ADMITIDO')
                    typ = rel.get('Type','').lower()
                    require(not any(x in typ for x in ('oleobject','attachedtemplate','externalLink'.lower(),'vbaproject','activex','altchunk')), 'CONTENIDO_NO_ADMITIDO')

    def xml(self, name):
        require(name in self.names)
        raw = self.z.read(name)
        require(len(raw) <= MAX_PART, 'LIMITE_DOCUMENTAL')
        # UTF-8 únicamente: evita encodings que eludan la comprobación de DTD.
        text = raw.decode('utf-8-sig', errors='strict')
        require('\x00' not in text and not re.search(r'<!\s*(DOCTYPE|ENTITY)', text, re.I), 'CONTENIDO_NO_ADMITIDO')
        require(not re.search(r'<\?xml[^>]*encoding\s*=\s*[\"\'](?!utf-8[\"\'])', text, re.I), 'FORMATO_NO_ADMITIDO')
        return ET.fromstring(text)

class Output:
    def __init__(self):
        self.rows=[]; self.count=0; self.text=0; self.warnings=[]
    def add(self, loc, cells):
        if not cells: return
        self.count += len(cells)
        self.text += sum(len(c['valor'] or '') for c in cells)
        require(len(self.rows)<MAX_ROWS and self.count<=MAX_CELLS and self.text<=MAX_TEXT and all(len(c['valor'] or '')<=12_000 for c in cells), 'LIMITE_DOCUMENTAL')
        self.rows.append({'ubicacion':loc,'celdas':cells})

def cell(loc, val, typ='TEXTO'):
    return {'ubicacion':loc,'valor':val,'tipo':typ}

def word_text(el):
    return ''.join(x.text or '' if x.tag==W+'t' else '\t' if x.tag==W+'tab' else '\n' if x.tag==W+'br' else '' for x in el.iter())

def docx(p, out):
    root=p.xml('word/document.xml'); body=root.find(W+'body'); require(body is not None)
    require(not any(x.tag in {W+'altChunk', W+'object', W+'fldSimple', W+'instrText', W+'del', W+'ins'} for x in root.iter()), 'CONTENIDO_NO_ADMITIDO')
    if any(x.tag in {W+'drawing',W+'pict'} for x in root.iter()): out.warnings.append('IMAGEN_NO_EXTRAIDA')
    if any(n.startswith(('word/header','word/footer','word/footnotes','word/endnotes')) for n in p.names): out.warnings.append('PARTES_WORD_NO_EXTRAIDAS')
    para=0; table=0
    for el in body:
        if el.tag==W+'p':
            para+=1; loc=f'Documento, párrafo {para}'
            val=word_text(el)
            if val.strip(): out.add(loc,[cell(loc,val)])
        elif el.tag==W+'tbl':
            table+=1
            require(sum(1 for _ in el.iter(W+'tbl'))==1, 'ESTRUCTURA_NO_ADMITIDA')
            for rn,tr in enumerate(el.findall(W+'tr'),1):
                loc=f'Tabla {table}, fila {rn}'; cells=[]
                for cn,tc in enumerate(tr.findall(W+'tc'),1):
                    props=tc.find(W+'tcPr')
                    require(props is None or (props.find(W+'gridSpan') is None and props.find(W+'vMerge') is None), 'ESTRUCTURA_NO_ADMITIDA')
                    val='\n'.join(word_text(x) for x in tc.findall(W+'p'))
                    cells.append(cell(f'{loc}, columna {cn}',val))
                out.add(loc,cells)
        elif el.tag!=W+'sectPr': out.warnings.append('ESTRUCTURA_WORD_NO_EXTRAIDA')

def xlsx(p,out):
    book=p.xml('xl/workbook.xml'); rels=p.xml('xl/_rels/workbook.xml.rels')
    paths={}
    for rel in rels:
        key=rel.get('Id'); target=rel.get('Target','')
        require(key and key not in paths and '\\' not in target and ':' not in target and '%' not in target and '?' not in target and '#' not in target)
        path=target.lstrip('/') if target.startswith('/') else posixpath.normpath(posixpath.join('xl',target))
        require(path.startswith('xl/') and path in p.names)
        paths[key]=(path,rel.get('Type',''))
    shared=[]
    estilos_generales=True
    for path,typ in paths.values():
        if typ.endswith('/styles'):
            xf=p.xml(path).find(S+'cellXfs')
            estilos_generales=xf is not None and len(xf)>0 and xf[0].get('numFmtId','0')=='0'
    for path,typ in paths.values():
        if typ.endswith('/sharedStrings'):
            require(not shared)
            shared=[''.join(x.text or '' for x in si.iter(S+'t')) for si in p.xml(path).findall(S+'si')]
            require(len(shared)<=MAX_CELLS and sum(map(len,shared))<=MAX_TEXT,'LIMITE_DOCUMENTAL')
    sheets=book.find(S+'sheets'); require(sheets is not None and 0<len(sheets)<=30,'LIMITE_DOCUMENTAL')
    used=set()
    for sheet in sheets:
        name=sheet.get('name',''); key=sheet.get(R+'id'); require(name and len(name)<=31 and not any(ord(x)<32 for x in name) and key in paths and key not in used)
        used.add(key); path,typ=paths[key]; require(typ.endswith('/worksheet'))
        if sheet.get('state','visible')!='visible': out.warnings.append('HOJA_OCULTA_INCLUIDA')
        root=p.xml(path); data=root.find(S+'sheetData'); require(data is not None)
        columnas_con_estilo=any(x.get('style','0')!='0' for x in root.iter(S+'col'))
        if root.find(S+'mergeCells') is not None: out.warnings.append('CELDAS_COMBINADAS_NO_PROPAGADAS')
        seenrows=set()
        for row in data.findall(S+'row'):
            rn=row.get('r',''); require(re.fullmatch(r'[1-9]\d{0,6}',rn) and int(rn)<=1048576 and rn not in seenrows)
            seenrows.add(rn); loc=f'Hoja {name}, fila {rn}'; cells=[]; seen=set()
            if row.get('hidden')=='1': out.warnings.append('FILA_OCULTA_INCLUIDA')
            for c in row.findall(S+'c'):
                addr=c.get('r',''); require(re.fullmatch(r'[A-Z]{1,3}'+rn,addr) and addr not in seen); seen.add(addr)
                cloc=f'Hoja {name}, celda {addr}'; typ=c.get('t','n'); val=c.findtext(S+'v')
                formula=c.find(S+'f')
                if formula is not None:
                    cells.append(cell(cloc,formula.text or '', 'FORMULA_NO_EVALUADA')); continue
                if typ=='s':
                    require(val is not None and re.fullmatch(r'\d{1,8}',val) and int(val)<len(shared)); val=shared[int(val)]; typ='TEXTO'
                elif typ=='inlineStr': val=''.join(t.text or '' for t in c.iter(S+'t')); typ='TEXTO'
                elif typ=='str': typ='TEXTO'
                elif typ=='n':
                    typ=('NUMERO_ORIGINAL' if estilos_generales and not columnas_con_estilo and row.get('s','0')=='0' and c.get('s','0')=='0' else 'NUMERO_ESTILO_NO_INTERPRETADO') if val is not None else 'VACIO'
                elif typ=='d': typ='FECHA_ORIGINAL'
                elif typ=='b': typ='BOOLEANO_ORIGINAL'
                elif typ=='e': typ='ERROR_ORIGINAL'
                else: raise Rejected('ESTRUCTURA_NO_ADMITIDA')
                cells.append(cell(cloc,val,typ))
            out.add(loc,cells)

def main():
    try:
        require(len(sys.argv)==2 and sys.argv[1] in ('docx','xlsx'))
        raw=sys.stdin.buffer.read(MAX_INPUT+1); require(0<len(raw)<=MAX_INPUT,'LIMITE_DOCUMENTAL')
        kind=sys.argv[1]; pack=Package(raw,kind); out=Output()
        (docx if kind=='docx' else xlsx)(pack,out)
        if not out.rows: out.warnings.append('SIN_TEXTO_EXTRAIBLE')
        result={'estado':'EXTRAIDO','formato':kind.upper(),'unidades':out.rows,'advertencias':sorted(set(out.warnings))}
    except Rejected as e: result={'estado':'NO_EXTRAIDO','codigo':str(e)}
    except (ValueError,RuntimeError,OSError,ET.ParseError,zipfile.BadZipFile,KeyError,OverflowError): result={'estado':'NO_EXTRAIDO','codigo':'FORMATO_NO_ADMITIDO'}
    sys.stdout.buffer.write(json.dumps(result,ensure_ascii=False,separators=(',',':')).encode('utf-8'))

if __name__=='__main__': main()
