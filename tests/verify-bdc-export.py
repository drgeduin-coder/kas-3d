import pathlib, sys, zipfile, xml.etree.ElementTree as ET, re, struct
p=pathlib.Path(sys.argv[1])
ns={'s':'http://schemas.openxmlformats.org/spreadsheetml/2006/main'}
with zipfile.ZipFile(p/'synthetic-bdc.xlsx') as z:
 assert z.testzip() is None
 for n in z.namelist(): ET.fromstring(z.read(n))
 wb=ET.fromstring(z.read('xl/workbook.xml'))
 assert [s.attrib['name'] for s in wb.findall('s:sheets/s:sheet',ns)]==['Ringkasan','Transaksi','Periode']
 summary=ET.fromstring(z.read('xl/worksheets/sheet1.xml'))
 values={c.attrib['r']:c.findtext('s:v',namespaces=ns) for c in summary.findall('.//s:c',ns)}
 assert [values[f'B{i}'] for i in range(4,9)]==['0','12500000','2750000','9750000','0'],values
 detail=ET.fromstring(z.read('xl/worksheets/sheet2.xml'))
 assert len(detail.findall('s:sheetData/s:row',ns))==4
 assert not detail.findall('.//s:f',ns)
 assert any('<img src=x onerror=alert(1)>'==t.text for t in detail.findall('.//s:t',ns))
print('PASS independent ZIP CRC, OpenXML parsing, sheet names, exact report totals, literal hostile text')
pdf=(p/'synthetic-bdc.pdf').read_bytes()
assert pdf.startswith(b'%PDF-1.4') and pdf.endswith(b'%%EOF\n')
xref=int(re.search(rb'startxref\n(\d+)\n%%EOF',pdf).group(1))
assert pdf[xref:xref+4]==b'xref'
for i,m in enumerate(re.finditer(rb'(?m)^(\d{10}) 00000 n $',pdf[xref:]),1):
 off=int(m.group(1));assert pdf[off:].startswith(f'{i} 0 obj'.encode())
count=int(re.search(rb'/Type /Pages /Count (\d+)',pdf).group(1))
assert count>=1
imgs=list(re.finditer(rb'/Subtype /Image /Width (\d+) /Height (\d+) /ColorSpace /DeviceRGB /BitsPerComponent 8 /Filter /DCTDecode /Length (\d+) >>\nstream\n',pdf))
assert len(imgs)==count
for m in imgs:
 w,h,n=map(int,m.groups());jpeg=pdf[m.end():m.end()+n];assert (w,h)==(1240,1754) and jpeg[:2]==b'\xff\xd8' and jpeg[-2:]==b'\xff\xd9'
 i=2;dims=None
 while i<len(jpeg):
  assert jpeg[i]==255
  while jpeg[i]==255:i+=1
  mark=jpeg[i];i+=1
  if mark in (0xd9,0xda):break
  size=int.from_bytes(jpeg[i:i+2],'big')
  if mark in (0xc0,0xc1,0xc2):dims=(int.from_bytes(jpeg[i+5:i+7],'big'),int.from_bytes(jpeg[i+3:i+5],'big'));break
  i+=size
 assert dims==(w,h),dims
print('PASS independent PDF xref, page tree, JPEG page dimensions; pages:',count)
print('Synthetic export sizes:',(p/'synthetic-bdc.xlsx').stat().st_size,len(pdf))
