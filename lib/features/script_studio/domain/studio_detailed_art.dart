// Original layered artwork. Keep text in separate editable scene elements.
const studioDetailedSvg = <String, String>{
  'project-window': r'''<svg xmlns="http://www.w3.org/2000/svg" width="400" height="305" viewBox="0 0 400 305"><g stroke="#263343" stroke-width="3" stroke-linecap="round" stroke-linejoin="round">
<rect x="9" y="12" width="384" height="285" rx="19" fill="#D9E7ED" stroke="none"/>
<rect x="3" y="3" width="384" height="285" rx="17" fill="#F3F9FC"/>
<path d="M3 44 L387 44" fill="none"/>
<circle cx="23" cy="23" r="6" fill="#EB796C" stroke="none"/><circle cx="43" cy="23" r="6" fill="#F2C263" stroke="none"/><circle cx="63" cy="23" r="6" fill="#79B698" stroke="none"/>
<path d="M23 77 L41 77 L49 86 L88 86 L88 111 L23 111Z" fill="#96C5DB"/>
<path d="M108 87 L210 87 M108 102 L166 102" fill="none" stroke="#53788F" stroke-width="7"/>
<rect x="22" y="131" width="91" height="134" rx="7" fill="#E0ECF3" stroke="none"/>
<path d="M36 151 L73 151 M36 172 L91 172 M47 194 L84 194 M47 215 L75 215 M36 241 L90 241" fill="none" stroke="#86A5B8" stroke-width="5"/>
<rect x="130" y="131" width="236" height="134" rx="7" fill="#263343" stroke="none"/>
<path d="M148 153 L176 153 M187 153 L226 153 M161 176 L208 176 M220 176 L280 176 M174 198 L241 198 M252 198 L335 198 M162 220 L194 220 M148 243 L174 243" fill="none" stroke="#8DCAE3" stroke-width="5"/>
<path d="M238 153 L279 153 M291 176 L337 176 M207 220 L275 220" fill="none" stroke="#EBC787" stroke-width="5"/>
</g></svg>''',
  'network-globe': r'''<svg xmlns="http://www.w3.org/2000/svg" width="200" height="135" viewBox="0 0 200 135"><g stroke="#263343" stroke-width="3" stroke-linecap="round" stroke-linejoin="round">
<rect x="10" y="8" width="178" height="116" rx="24" fill="#E2F1F9" stroke="none"/>
<circle cx="65" cy="51" r="32" fill="#FFFFFF"/><ellipse cx="65" cy="51" rx="14" ry="32" fill="none"/>
<path d="M35 39 L95 39 M35 63 L95 63 M86 84 L116 101 L140 80" fill="none"/>
<rect x="120" y="39" width="61" height="47" rx="5" fill="#8CC7DE"/><path d="M150 86 L150 100 M138 101 L164 101 M132 51 L160 51 M132 62 L151 62" fill="none"/>
</g></svg>''',
  'storage-database': r'''<svg xmlns="http://www.w3.org/2000/svg" width="215" height="142" viewBox="0 0 215 142"><g stroke="#263343" stroke-width="3" stroke-linecap="round" stroke-linejoin="round">
<rect x="3" y="5" width="199" height="124" rx="25" fill="#FFF2CE" stroke="none"/>
<path d="M53 31 L53 100 C53 126 155 126 155 100 L155 31" fill="#F5CD72"/>
<ellipse cx="104" cy="31" rx="51" ry="20" fill="#FFF4D3"/>
<path d="M53 62 C53 88 155 88 155 62 M53 91 C53 117 155 117 155 91" fill="none"/>
<circle cx="142" cy="113" r="22" fill="#FFFFFF"/><path d="M131 112 L139 121 L153 104" fill="none" stroke="#50866E" stroke-width="4"/>
</g></svg>''',
  'url-link': r'''<svg xmlns="http://www.w3.org/2000/svg" width="200" height="128" viewBox="0 0 200 128"><g stroke="#263343" stroke-width="3" stroke-linecap="round" stroke-linejoin="round">
<rect x="4" y="4" width="185" height="117" rx="25" fill="#E3F0E5" stroke="none"/>
<path d="M91 34 L74 20 Q61 12 48 27 L25 54 Q16 68 29 80 Q43 94 57 80 L68 68 M101 83 L117 98 Q132 108 145 91 L169 63 Q179 48 164 37 Q150 25 138 40 L123 55" fill="#FFFFFF" stroke="#447F66" stroke-width="9"/>
<path d="M69 66 L124 52" fill="none" stroke="#447F66" stroke-width="8"/>
</g></svg>''',
  'state-gear': r'''<svg xmlns="http://www.w3.org/2000/svg" width="215" height="127" viewBox="0 0 215 127"><g stroke="#263343" stroke-width="3" stroke-linecap="round" stroke-linejoin="round">
<rect x="3" y="4" width="205" height="117" rx="25" fill="#EEE7F8" stroke="none"/>
<path d="M49 36 L158 36 L158 94 L49 94Z" fill="none" stroke="#8770AE"/>
<rect x="25" y="14" width="49" height="38" rx="9" fill="#FFFFFF"/>
<rect x="131" y="14" width="49" height="38" rx="9" fill="#BCA8DD"/>
<rect x="78" y="76" width="49" height="38" rx="9" fill="#FFFFFF"/>
<path d="M85 36 L107 36 L101 30 M158 62 L158 73 L151 67 M64 94 L55 94 L62 87" fill="none"/>
<circle cx="49" cy="33" r="7" fill="#BCA8DD" stroke="none"/><path d="M143 33 L168 33 M91 95 L114 95" fill="none" stroke-width="4"/>
</g></svg>''',
  'thinking-developer': r'''<svg xmlns="http://www.w3.org/2000/svg" width="300" height="330" viewBox="0 0 300 330"><g stroke="#263343" stroke-width="3" stroke-linecap="round" stroke-linejoin="round">
<path d="M25 296 Q14 255 38 215 Q55 190 89 186 L151 185 Q198 198 206 243 L216 316 L24 316Z" fill="#86AFC4"/>
<path d="M66 201 L91 225 L122 204 L146 225 L168 196 L178 314 L60 314Z" fill="#46768F"/>
<path d="M88 164 L86 192 Q116 222 145 189 L139 157" fill="#EAC1A1"/>
<path d="M54 79 Q53 31 113 29 Q171 27 175 89 L169 140 Q159 179 122 184 Q79 181 66 145 L53 119Z" fill="#F6D6B8"/>
<path d="M59 120 Q38 102 46 71 Q26 42 66 29 Q78 3 109 22 Q142 2 160 29 Q192 24 184 56 Q201 77 173 103 L162 66 Q143 76 134 49 Q108 78 77 72 L72 115Z" fill="#3D3A3B"/>
<path d="M35 246 Q42 232 50 225 M56 277 L66 269 M158 201 L164 213 M94 229 L96 247" fill="none" stroke="#557F96" stroke-width="2"/><path d="M60 62 Q75 45 95 44 M119 35 Q142 27 156 42" fill="none" stroke="#6E5B50"/>
<path d="M67 111 Q48 95 47 119 Q51 140 67 134" fill="#F6D6B8"/>
<path d="M155 132 Q149 153 140 159" fill="none" stroke="#D5A285" stroke-width="2"/><rect x="76" y="92" width="40" height="34" rx="12" fill="#FFFFFF" fill-opacity="0.6"/>
<rect x="128" y="89" width="40" height="34" rx="12" fill="#FFFFFF" fill-opacity="0.6"/>
<path d="M116 103 Q123 99 128 103 M76 102 L63 99 M126 113 L120 137 L131 138 M106 151 Q122 158 140 146" fill="none"/>
<path d="M87 83 L104 79 M137 77 L152 80" fill="none"/>
<ellipse cx="100" cy="108" rx="3" ry="5" fill="#263343"/><ellipse cx="146" cy="105" rx="3" ry="5" fill="#263343"/>
<path d="M38 251 Q45 274 81 280 L118 236 L139 249 Q118 303 83 309 Q52 311 30 284" fill="#86AFC4"/>
<path d="M114 238 L120 202 Q117 187 124 172 L136 152 Q142 144 148 151 L136 176 Q156 160 159 169 L150 190 Q165 181 166 191 L149 221 L138 249Z" fill="#F6D6B8"/>
<path d="M194 290 L126 290 L142 222 Q144 214 155 215 L273 215 Q283 215 280 227 L261 299 L128 299Z" fill="#DCE5EB"/>
<path d="M126 299 L270 299 L280 308 Q226 316 118 308Z" fill="#A4B5C4"/>
<circle cx="211" cy="258" r="11" fill="#FFFFFF"/>
<path d="M8 317 L289 317 M178 223 L265 223" fill="none"/>
</g></svg>''',
};
