extends RefCounted
## Extra SVG drawn over Char's art for outfits that change his shape, not just
## his colours (Defs.OUTFITS "overlay"). Same viewBox as assets/char/*.svg
## (x 20..180, y 0..252; head flame ~y 12..128, eye ~(100, 92), torso
## y 128..198, legs y 194..250). Inserted just before </svg>, so it covers
## everything; ids are prefixed "o" to stay clear of the base art's.

## Great helm (13th-century style): a riveted iron barrel with a flat crown
## plate, a gold-edged brow band and nasal strip forming a cross (red enamel
## inlay), narrow eye slits with fire licking out of them, and cross-shaped
## breaths on one cheek. The head flame is hidden by the outfit's "swap".
const HELM := """
<defs>
<linearGradient id="oHelm" x1="0" y1="0" x2="1" y2="0"><stop offset="0" stop-color="#26242b"/><stop offset=".12" stop-color="#5a5664"/><stop offset=".2" stop-color="#8a8596"/><stop offset=".28" stop-color="#46434f"/><stop offset=".62" stop-color="#1e1d24"/><stop offset=".9" stop-color="#0c0b0f"/><stop offset="1" stop-color="#1a1920"/></linearGradient>
<linearGradient id="oCrown" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#6a6674"/><stop offset=".5" stop-color="#34313b"/><stop offset="1" stop-color="#121116"/></linearGradient>
<linearGradient id="oStrip" x1="0" y1="0" x2="1" y2="0"><stop offset="0" stop-color="#6e6a7a"/><stop offset=".5" stop-color="#2e2c35"/><stop offset="1" stop-color="#131217"/></linearGradient>
<linearGradient id="oGold" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#ffe9a8"/><stop offset=".45" stop-color="#d4a530"/><stop offset="1" stop-color="#6a4c16"/></linearGradient>
<linearGradient id="oShade" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#000" stop-opacity="0"/><stop offset=".75" stop-color="#000" stop-opacity="0"/><stop offset="1" stop-color="#000" stop-opacity=".45"/></linearGradient>
<radialGradient id="oGlow"><stop offset="0" stop-color="#ffb238" stop-opacity=".55"/><stop offset="1" stop-color="#ff6a1f" stop-opacity="0"/></radialGradient>
<linearGradient id="oSlit" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#fff3c4"/><stop offset=".6" stop-color="#ffb238"/><stop offset="1" stop-color="#d8341c"/></linearGradient>
</defs>
<path d="M66 48 L63.5 127 Q100 139 136.5 127 L134 48 Q100 57 66 48Z" fill="url(#oHelm)"/>
<path d="M66 48 L63.5 127 Q100 139 136.5 127 L134 48 Q100 57 66 48Z" fill="url(#oShade)"/>
<ellipse cx="100" cy="47.5" rx="34" ry="7.5" fill="url(#oCrown)"/>
<ellipse cx="100" cy="47.5" rx="34" ry="7.5" fill="none" stroke="url(#oGold)" stroke-width="1.6"/>
<path d="M76 45 Q90 42 104 43" stroke="#a9a4b4" stroke-width="1.2" fill="none" opacity=".5"/>
<g fill="#1a1920" stroke="#8a8596" stroke-width=".5"><circle cx="72" cy="50.5" r="1.3"/><circle cx="84" cy="53.5" r="1.3"/><circle cx="116" cy="53.5" r="1.3"/><circle cx="128" cy="50.5" r="1.3"/></g>
<path d="M65 66 Q100 75 135 66" stroke="#121116" stroke-width="1.4" fill="none" opacity=".8"/>
<path d="M65 67.5 Q100 76.5 135 67.5" stroke="#8a8596" stroke-width=".7" fill="none" opacity=".45"/>
<path d="M64.6 74 Q100 83 135.4 74 L135.4 80 Q100 89 64.6 80Z" fill="url(#oStrip)"/>
<path d="M64.6 74 Q100 83 135.4 74 M64.6 80 Q100 89 135.4 80" stroke="url(#oGold)" stroke-width="1.3" fill="none"/>
<path d="M66 77 Q100 86 134 77" stroke="#8e1418" stroke-width="1.6" fill="none"/>
<path d="M68 81.5 Q82 85.5 95.5 86.5 L95.5 90 Q82 89 68 85Z" fill="#050406"/>
<path d="M104.5 86.5 Q118 85.5 132 81.5 L132 85 Q118 89 104.5 90Z" fill="#050406"/>
<path d="M70 82.6 Q82 86 94 87.2 L94 88.8 Q82 87.8 70 84.2Z" fill="url(#oSlit)"/>
<path d="M106 87.2 Q118 86 130 82.6 L130 84.2 Q118 87.8 106 88.8Z" fill="url(#oSlit)"/>
<ellipse cx="82" cy="80" rx="16" ry="9" fill="url(#oGlow)"/>
<ellipse cx="118" cy="80" rx="16" ry="9" fill="url(#oGlow)"/>
<path d="M96 56.5 L104 56.5 L104.5 133 Q100 133.6 95.5 133Z" fill="url(#oStrip)"/>
<path d="M96 56.5 L95.5 133 M104 56.5 L104.5 133" stroke="url(#oGold)" stroke-width="1.3"/>
<path d="M100 58 L100 132" stroke="#8e1418" stroke-width="1.6"/>
<g fill="url(#oGold)"><circle cx="100" cy="62" r="1.5"/><circle cx="100" cy="98" r="1.5"/><circle cx="100" cy="110" r="1.5"/><circle cx="100" cy="122" r="1.5"/></g>
<g fill="#050406"><path d="M112 99 h2 v-2.5 h2 v2.5 h2 v2 h-2 v2.5 h-2 v-2.5 h-2Z"/><path d="M121 98 h2 v-2.5 h2 v2.5 h2 v2 h-2 v2.5 h-2 v-2.5 h-2Z"/><path d="M112 108 h2 v-2.5 h2 v2.5 h2 v2 h-2 v2.5 h-2 v-2.5 h-2Z"/><path d="M121 107 h2 v-2.5 h2 v2.5 h2 v2 h-2 v2.5 h-2 v-2.5 h-2Z"/><path d="M112 117 h2 v-2.5 h2 v2.5 h2 v2 h-2 v2.5 h-2 v-2.5 h-2Z"/><path d="M121 116 h2 v-2.5 h2 v2.5 h2 v2 h-2 v2.5 h-2 v-2.5 h-2Z"/></g>
<path d="M63.5 122 Q100 134 136.5 122 L136.5 127 Q100 139 63.5 127Z" fill="url(#oStrip)"/>
<path d="M63.5 122 Q100 134 136.5 122 M63.5 127 Q100 139 136.5 127" stroke="url(#oGold)" stroke-width="1.3" fill="none"/>
<g fill="#1a1920" stroke="#8a8596" stroke-width=".5"><circle cx="70" cy="126.5" r="1.3"/><circle cx="82" cy="129.5" r="1.3"/><circle cx="118" cy="129.5" r="1.3"/><circle cx="130" cy="126.5" r="1.3"/><circle cx="68" cy="77.5" r="1.2"/><circle cx="132" cy="77.5" r="1.2"/></g>
<path d="M68.5 60 L67 118" stroke="#c4c0cf" stroke-width="1.4" opacity=".35"/>
<path d="M65 92 L64.2 120" stroke="#9fb2ff" stroke-width="1.6" opacity=".3"/>
<path d="M72 84 C68 78 69 72 72 67 C72.5 72 75 73 76 70 C77 75 80 78 82 85Z" fill="url(#flameO)" opacity=".9"/>
<path d="M80 86 C78 80 80 75 83 72 C83 76 86 77 87 75 C88 79 90 82 90 87Z" fill="url(#flameO)" opacity=".9"/>
<path d="M75 84.5 C74 80 75.5 77 77 75.5 C77.5 78.5 79 80 80 85.5Z" fill="url(#flameM)"/>
<path d="M83 86.5 C82 83 83 80.5 84.5 79 C85 81.5 86.5 83 87 87Z" fill="url(#flameM)"/>
<path d="M128 84 C132 78 131 72 128 67 C127.5 72 125 73 124 70 C123 75 120 78 118 85Z" fill="url(#flameO)" opacity=".9"/>
<path d="M120 86 C122 80 120 75 117 72 C117 76 114 77 113 75 C112 79 110 82 110 87Z" fill="url(#flameO)" opacity=".9"/>
<path d="M125 84.5 C126 80 124.5 77 123 75.5 C122.5 78.5 121 80 120 85.5Z" fill="url(#flameM)"/>
<path d="M117 86.5 C118 83 117 80.5 115.5 79 C115 81.5 113.5 83 113 87Z" fill="url(#flameM)"/>
"""

## Greek robes: a white chiton to the shins with a gold meander hem, a blue
## himation over one shoulder pinned with a gold brooch, draped sleeves, a
## gold cord belt and a laurel wreath round the flame. (The armour underneath
## is recoloured to bronze, so the arms and shins read as bracers and greaves.)
const ROBES := """
<defs>
<linearGradient id="oCloth" x1="0" y1="0" x2="1" y2="0"><stop offset="0" stop-color="#fffdf7"/><stop offset=".55" stop-color="#ece5d6"/><stop offset="1" stop-color="#b9ae99"/></linearGradient>
<linearGradient id="oSash" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#4a72c4"/><stop offset=".6" stop-color="#2a4a94"/><stop offset="1" stop-color="#16285a"/></linearGradient>
<linearGradient id="oGold" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#ffe9a8"/><stop offset=".5" stop-color="#d4a530"/><stop offset="1" stop-color="#7a5a1e"/></linearGradient>
<pattern id="oKey" x="0" y="223" width="10" height="9" patternUnits="userSpaceOnUse"><rect width="10" height="9" fill="#d4a530"/><path d="M1 8 L1 1 L8 1 L8 6 L4 6 L4 4" stroke="#7a5a1e" stroke-width="1.3" fill="none"/></pattern>
</defs>
<path d="M66 128 Q100 141 134 128 L139 152 Q141 192 144 234 Q100 245 56 234 Q59 192 61 152Z" fill="url(#oCloth)"/>
<path d="M58 222 Q100 232 142 222 L143.5 234 Q100 245 56.5 234Z" fill="url(#oKey)"/>
<path d="M58 222 Q100 232 142 222 M56.5 234 Q100 245 143.5 234" stroke="#7a5a1e" stroke-width="1" fill="none"/>
<g stroke="#a99d86" stroke-width="1.4" fill="none" opacity=".7"><path d="M74 182 Q72 204 70 226"/><path d="M86 184 Q85 206 85 230"/><path d="M100 184 L100 232"/><path d="M114 184 Q115 206 115 230"/><path d="M126 182 Q128 204 130 226"/><path d="M80 146 Q84 162 82 176"/><path d="M120 146 Q116 162 118 176"/></g>
<path d="M62 178 Q100 190 138 178" stroke="url(#oGold)" stroke-width="3.2" fill="none"/>
<path d="M98 186 Q96 196 93 204 M102 186 Q104 196 107 204" stroke="url(#oGold)" stroke-width="2" fill="none"/>
<path d="M64 132 Q72 126 80 134 L140 206 Q140 214 132 214 L118 210 L68 146Z" fill="url(#oSash)"/>
<g stroke="#122048" stroke-width="1.2" fill="none" opacity=".6"><path d="M76 140 L134 208"/><path d="M70 144 L122 208"/></g>
<path d="M66 134 L74 140" stroke="url(#oGold)" stroke-width="1.5"/>
<ellipse cx="56" cy="148" rx="19" ry="13" fill="url(#oCloth)"/>
<ellipse cx="144" cy="148" rx="19" ry="13" fill="url(#oCloth)"/>
<path d="M44 152 Q56 162 68 152 M132 152 Q144 162 156 152" stroke="#a99d86" stroke-width="1.3" fill="none" opacity=".75"/>
<path d="M40 146 Q56 136 72 140 Q66 134 56 134 Q44 136 40 146Z" fill="url(#oSash)"/>
<circle cx="70" cy="138" r="5" fill="url(#oGold)"/><circle cx="70" cy="138" r="2" fill="#7a5a1e"/>
<g fill="url(#oGold)" stroke="#7a5a1e" stroke-width=".6">
<path d="M72 64 Q100 74 128 64" stroke="url(#oGold)" stroke-width="2" fill="none"/>
<ellipse cx="74" cy="62" rx="5" ry="2.4" transform="rotate(-40 74 62)"/>
<ellipse cx="80" cy="67.5" rx="5" ry="2.4" transform="rotate(-25 80 67.5)"/>
<ellipse cx="78" cy="61" rx="4.6" ry="2.2" transform="rotate(-70 78 61)"/>
<ellipse cx="88" cy="70.5" rx="5" ry="2.4" transform="rotate(-12 88 70.5)"/>
<ellipse cx="86" cy="64.5" rx="4.6" ry="2.2" transform="rotate(-60 86 64.5)"/>
<ellipse cx="126" cy="62" rx="5" ry="2.4" transform="rotate(40 126 62)"/>
<ellipse cx="120" cy="67.5" rx="5" ry="2.4" transform="rotate(25 120 67.5)"/>
<ellipse cx="122" cy="61" rx="4.6" ry="2.2" transform="rotate(70 122 61)"/>
<ellipse cx="112" cy="70.5" rx="5" ry="2.4" transform="rotate(12 112 70.5)"/>
<ellipse cx="114" cy="64.5" rx="4.6" ry="2.2" transform="rotate(60 114 64.5)"/>
<circle cx="100" cy="72.5" r="2.2"/>
</g>
"""

## Seraph Knight: white feathered wings behind Char, the feather tips running
## yellow, orange and red, and a gold halo over his flame (back arc in
## ANGEL_BACK, front arc in ANGEL). Wings need the wider canvas (Defs.OUTFITS
## "wide"). Each wing is two pieces from tools/make_wings.py: WING_INNER
## (forearm, secondaries, wrist joint) turns at WING_SHOULDER, WING_OUTER
## (hand, primaries, alula) turns at WING_WRIST, so char_unit.gd can fold
## them between waves. Left wing; the right is mirrored about x = 100.
const WING_DEFS := """
<defs>
<linearGradient id="oFeather" x1="0" y1="1" x2="0" y2="0"><stop offset="0" stop-color="#ffffff"/><stop offset=".5" stop-color="#f8f3ea"/><stop offset=".68" stop-color="#ffe27a"/><stop offset=".82" stop-color="#ff9a2a"/><stop offset="1" stop-color="#d8261c"/></linearGradient>
<linearGradient id="oCovert" x1="0" y1="1" x2="0" y2="0"><stop offset="0" stop-color="#ffffff"/><stop offset=".7" stop-color="#f4eee2"/><stop offset=".9" stop-color="#ffe9a0"/><stop offset="1" stop-color="#ffc14a"/></linearGradient>
<linearGradient id="oBone" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#ffffff"/><stop offset="1" stop-color="#ddd4c4"/></linearGradient>
<linearGradient id="oGold" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#fff2b8"/><stop offset=".5" stop-color="#e8b83a"/><stop offset="1" stop-color="#8a6420"/></linearGradient>
<radialGradient id="oAura"><stop offset="0" stop-color="#fff3c4" stop-opacity=".35"/><stop offset="1" stop-color="#ffb238" stop-opacity="0"/></radialGradient>
</defs>
"""

const ANGEL_BACK := WING_DEFS + """
<ellipse cx="100" cy="24" rx="34" ry="12" fill="url(#oAura)"/>
<path d="M76 26 Q100 14 124 26" stroke="url(#oGold)" stroke-width="3.2" fill="none" opacity=".85"/>
"""

const WING_INNER := """
<g transform="translate(84 158) scale(0.814) translate(-84 -134)">
<g transform="translate(44.8 33.5) rotate(-176.0)"><path d="M0 0 C7.6 -11.5 8.0 -46.1 0 -64.0 C-5.6 -51.2 -6.8 -14.1 0 0Z" fill="url(#oFeather)" stroke="#a89a84" stroke-width=".6"/><path d="M0 -2 L0 -58.9" stroke="#cfc4b2" stroke-width=".8"/></g>
<g transform="translate(51.0 42.5) rotate(-177.1)"><path d="M0 0 C7.6 -11.1 8.0 -44.2 0 -61.4 C-5.6 -49.1 -6.8 -13.5 0 0Z" fill="url(#oFeather)" stroke="#a89a84" stroke-width=".6"/><path d="M0 -2 L0 -56.5" stroke="#cfc4b2" stroke-width=".8"/></g>
<g transform="translate(56.9 52.5) rotate(-178.3)"><path d="M0 0 C7.6 -10.6 8.0 -42.4 0 -58.9 C-5.6 -47.1 -6.8 -12.9 0 0Z" fill="url(#oFeather)" stroke="#a89a84" stroke-width=".6"/><path d="M0 -2 L0 -54.1" stroke="#cfc4b2" stroke-width=".8"/></g>
<g transform="translate(62.4 63.5) rotate(-179.4)"><path d="M0 0 C7.6 -10.1 8.0 -40.5 0 -56.3 C-5.6 -45.0 -6.8 -12.4 0 0Z" fill="url(#oFeather)" stroke="#a89a84" stroke-width=".6"/><path d="M0 -2 L0 -51.8" stroke="#cfc4b2" stroke-width=".8"/></g>
<g transform="translate(67.5 75.5) rotate(-180.6)"><path d="M0 0 C7.6 -9.7 8.0 -38.7 0 -53.7 C-5.6 -43.0 -6.8 -11.8 0 0Z" fill="url(#oFeather)" stroke="#a89a84" stroke-width=".6"/><path d="M0 -2 L0 -49.4" stroke="#cfc4b2" stroke-width=".8"/></g>
<g transform="translate(72.2 88.6) rotate(-181.7)"><path d="M0 0 C7.6 -9.2 8.0 -36.8 0 -51.1 C-5.6 -40.9 -6.8 -11.3 0 0Z" fill="url(#oFeather)" stroke="#a89a84" stroke-width=".6"/><path d="M0 -2 L0 -47.1" stroke="#cfc4b2" stroke-width=".8"/></g>
<g transform="translate(76.5 102.6) rotate(-182.9)"><path d="M0 0 C7.6 -8.7 8.0 -35.0 0 -48.6 C-5.6 -38.9 -6.8 -10.7 0 0Z" fill="url(#oFeather)" stroke="#a89a84" stroke-width=".6"/><path d="M0 -2 L0 -44.7" stroke="#cfc4b2" stroke-width=".8"/></g>
<g transform="translate(80.4 117.7) rotate(-184.0)"><path d="M0 0 C7.6 -8.3 8.0 -33.1 0 -46.0 C-5.6 -36.8 -6.8 -10.1 0 0Z" fill="url(#oFeather)" stroke="#a89a84" stroke-width=".6"/><path d="M0 -2 L0 -42.3" stroke="#cfc4b2" stroke-width=".8"/></g>
<g transform="translate(81.1 124.4) rotate(-178.0)"><path d="M0 0 C7.1 -5.4 7.5 -21.6 0 -30.0 C-5.2 -24.0 -6.4 -6.6 0 0Z" fill="url(#oCovert)" stroke="#a89a84" stroke-width=".6"/></g>
<g transform="translate(77.0 108.2) rotate(-176.3)"><path d="M0 0 C7.1 -5.4 7.5 -21.6 0 -30.0 C-5.2 -24.0 -6.4 -6.6 0 0Z" fill="url(#oCovert)" stroke="#a89a84" stroke-width=".6"/></g>
<g transform="translate(72.4 93.2) rotate(-174.6)"><path d="M0 0 C7.1 -5.4 7.5 -21.6 0 -30.0 C-5.2 -24.0 -6.4 -6.6 0 0Z" fill="url(#oCovert)" stroke="#a89a84" stroke-width=".6"/></g>
<g transform="translate(67.5 79.4) rotate(-172.9)"><path d="M0 0 C7.1 -5.4 7.5 -21.6 0 -30.0 C-5.2 -24.0 -6.4 -6.6 0 0Z" fill="url(#oCovert)" stroke="#a89a84" stroke-width=".6"/></g>
<g transform="translate(62.0 66.7) rotate(-171.1)"><path d="M0 0 C7.1 -5.4 7.5 -21.6 0 -30.0 C-5.2 -24.0 -6.4 -6.6 0 0Z" fill="url(#oCovert)" stroke="#a89a84" stroke-width=".6"/></g>
<g transform="translate(56.2 55.1) rotate(-169.4)"><path d="M0 0 C7.1 -5.4 7.5 -21.6 0 -30.0 C-5.2 -24.0 -6.4 -6.6 0 0Z" fill="url(#oCovert)" stroke="#a89a84" stroke-width=".6"/></g>
<g transform="translate(49.9 44.7) rotate(-167.7)"><path d="M0 0 C7.1 -5.4 7.5 -21.6 0 -30.0 C-5.2 -24.0 -6.4 -6.6 0 0Z" fill="url(#oCovert)" stroke="#a89a84" stroke-width=".6"/></g>
<g transform="translate(43.1 35.4) rotate(-166.0)"><path d="M0 0 C7.1 -5.4 7.5 -21.6 0 -30.0 C-5.2 -24.0 -6.4 -6.6 0 0Z" fill="url(#oCovert)" stroke="#a89a84" stroke-width=".6"/></g>
<g transform="translate(81.1 121.4) rotate(-174.0)"><path d="M0 0 C7.1 -3.2 7.5 -13.0 0 -18.0 C-5.2 -14.4 -6.4 -4.0 0 0Z" fill="url(#oCovert)" stroke="#a89a84" stroke-width=".6"/></g>
<g transform="translate(77.0 105.2) rotate(-172.3)"><path d="M0 0 C7.1 -3.2 7.5 -13.0 0 -18.0 C-5.2 -14.4 -6.4 -4.0 0 0Z" fill="url(#oCovert)" stroke="#a89a84" stroke-width=".6"/></g>
<g transform="translate(72.4 90.2) rotate(-170.6)"><path d="M0 0 C7.1 -3.2 7.5 -13.0 0 -18.0 C-5.2 -14.4 -6.4 -4.0 0 0Z" fill="url(#oCovert)" stroke="#a89a84" stroke-width=".6"/></g>
<g transform="translate(67.5 76.4) rotate(-168.9)"><path d="M0 0 C7.1 -3.2 7.5 -13.0 0 -18.0 C-5.2 -14.4 -6.4 -4.0 0 0Z" fill="url(#oCovert)" stroke="#a89a84" stroke-width=".6"/></g>
<g transform="translate(62.0 63.7) rotate(-167.1)"><path d="M0 0 C7.1 -3.2 7.5 -13.0 0 -18.0 C-5.2 -14.4 -6.4 -4.0 0 0Z" fill="url(#oCovert)" stroke="#a89a84" stroke-width=".6"/></g>
<g transform="translate(56.2 52.1) rotate(-165.4)"><path d="M0 0 C7.1 -3.2 7.5 -13.0 0 -18.0 C-5.2 -14.4 -6.4 -4.0 0 0Z" fill="url(#oCovert)" stroke="#a89a84" stroke-width=".6"/></g>
<g transform="translate(49.9 41.7) rotate(-163.7)"><path d="M0 0 C7.1 -3.2 7.5 -13.0 0 -18.0 C-5.2 -14.4 -6.4 -4.0 0 0Z" fill="url(#oCovert)" stroke="#a89a84" stroke-width=".6"/></g>
<g transform="translate(43.1 32.4) rotate(-162.0)"><path d="M0 0 C7.1 -3.2 7.5 -13.0 0 -18.0 C-5.2 -14.4 -6.4 -4.0 0 0Z" fill="url(#oCovert)" stroke="#a89a84" stroke-width=".6"/></g>
<path d="M84 134 Q70 64 42 30" stroke="#b9ad98" stroke-width="13" stroke-linecap="round" fill="none"/><path d="M84 134 Q70 64 42 30" stroke="url(#oBone)" stroke-width="11" stroke-linecap="round" fill="none"/><path d="M83 132 Q69 61.5 42 27.5" stroke="#ffffff" stroke-width="3" stroke-linecap="round" fill="none" opacity=".9"/>
<circle cx="42" cy="30" r="7.5" fill="url(#oBone)" stroke="#a89a84" stroke-width=".8"/>
<circle cx="40.5" cy="28" r="3" fill="#ffffff"/>
<path d="M37 34 Q42 37 47 34" stroke="#a89a84" stroke-width=".8" fill="none"/>
</g>
"""

const WING_OUTER := """
<g transform="translate(84 158) scale(0.814) translate(-84 -134)">
<g transform="translate(35.8 31.2) rotate(-172.0)"><path d="M0 0 C7.6 -12.6 8.0 -50.4 0 -70.0 C-5.6 -56.0 -6.8 -15.4 0 0Z" fill="url(#oFeather)" stroke="#a89a84" stroke-width=".6"/><path d="M0 -2 L0 -64.4" stroke="#cfc4b2" stroke-width=".8"/></g>
<g transform="translate(30.4 32.9) rotate(-164.5)"><path d="M0 0 C7.6 -13.2 8.0 -52.6 0 -73.1 C-5.6 -58.5 -6.8 -16.1 0 0Z" fill="url(#oFeather)" stroke="#a89a84" stroke-width=".6"/><path d="M0 -2 L0 -67.2" stroke="#cfc4b2" stroke-width=".8"/></g>
<g transform="translate(25.0 35.0) rotate(-157.0)"><path d="M0 0 C7.6 -13.6 8.0 -54.4 0 -75.6 C-5.6 -60.5 -6.8 -16.6 0 0Z" fill="url(#oFeather)" stroke="#a89a84" stroke-width=".6"/><path d="M0 -2 L0 -69.5" stroke="#cfc4b2" stroke-width=".8"/></g>
<g transform="translate(19.8 37.7) rotate(-149.5)"><path d="M0 0 C7.6 -13.9 8.0 -55.4 0 -77.0 C-5.6 -61.6 -6.8 -16.9 0 0Z" fill="url(#oFeather)" stroke="#a89a84" stroke-width=".6"/><path d="M0 -2 L0 -70.8" stroke="#cfc4b2" stroke-width=".8"/></g>
<g transform="translate(14.8 40.8) rotate(-142.0)"><path d="M0 0 C7.6 -13.9 8.0 -55.4 0 -77.0 C-5.6 -61.6 -6.8 -16.9 0 0Z" fill="url(#oFeather)" stroke="#a89a84" stroke-width=".6"/><path d="M0 -2 L0 -70.8" stroke="#cfc4b2" stroke-width=".8"/></g>
<g transform="translate(9.9 44.3) rotate(-134.5)"><path d="M0 0 C7.6 -13.6 8.0 -54.4 0 -75.5 C-5.6 -60.4 -6.8 -16.6 0 0Z" fill="url(#oFeather)" stroke="#a89a84" stroke-width=".6"/><path d="M0 -2 L0 -69.4" stroke="#cfc4b2" stroke-width=".8"/></g>
<g transform="translate(5.1 48.4) rotate(-127.0)"><path d="M0 0 C7.6 -13.1 8.0 -52.3 0 -72.6 C-5.6 -58.1 -6.8 -16.0 0 0Z" fill="url(#oFeather)" stroke="#a89a84" stroke-width=".6"/><path d="M0 -2 L0 -66.8" stroke="#cfc4b2" stroke-width=".8"/></g>
<g transform="translate(0.5 53.0) rotate(-119.5)"><path d="M0 0 C7.6 -12.3 8.0 -49.4 0 -68.6 C-5.6 -54.9 -6.8 -15.1 0 0Z" fill="url(#oFeather)" stroke="#a89a84" stroke-width=".6"/><path d="M0 -2 L0 -63.1" stroke="#cfc4b2" stroke-width=".8"/></g>
<g transform="translate(-4.0 58.0) rotate(-112.0)"><path d="M0 0 C7.6 -11.5 8.0 -46.1 0 -64.0 C-5.6 -51.2 -6.8 -14.1 0 0Z" fill="url(#oFeather)" stroke="#a89a84" stroke-width=".6"/><path d="M0 -2 L0 -58.9" stroke="#cfc4b2" stroke-width=".8"/></g>
<g transform="translate(37.9 34.8) rotate(-166.0)"><path d="M0 0 C6.6 -4.9 7.0 -19.4 0 -27.0 C-4.9 -21.6 -6.0 -5.9 0 0Z" fill="url(#oCovert)" stroke="#a89a84" stroke-width=".6"/></g>
<g transform="translate(29.7 37.1) rotate(-156.0)"><path d="M0 0 C6.6 -4.9 7.0 -19.4 0 -27.0 C-4.9 -21.6 -6.0 -5.9 0 0Z" fill="url(#oCovert)" stroke="#a89a84" stroke-width=".6"/></g>
<g transform="translate(21.8 40.6) rotate(-146.0)"><path d="M0 0 C6.6 -4.9 7.0 -19.4 0 -27.0 C-4.9 -21.6 -6.0 -5.9 0 0Z" fill="url(#oCovert)" stroke="#a89a84" stroke-width=".6"/></g>
<g transform="translate(14.2 45.1) rotate(-136.0)"><path d="M0 0 C6.6 -4.9 7.0 -19.4 0 -27.0 C-4.9 -21.6 -6.0 -5.9 0 0Z" fill="url(#oCovert)" stroke="#a89a84" stroke-width=".6"/></g>
<g transform="translate(7.0 50.7) rotate(-126.0)"><path d="M0 0 C6.6 -4.9 7.0 -19.4 0 -27.0 C-4.9 -21.6 -6.0 -5.9 0 0Z" fill="url(#oCovert)" stroke="#a89a84" stroke-width=".6"/></g>
<g transform="translate(0.1 57.4) rotate(-116.0)"><path d="M0 0 C6.6 -4.9 7.0 -19.4 0 -27.0 C-4.9 -21.6 -6.0 -5.9 0 0Z" fill="url(#oCovert)" stroke="#a89a84" stroke-width=".6"/></g>
<g transform="translate(37.9 31.8) rotate(-162.0)"><path d="M0 0 C6.6 -2.9 7.0 -11.7 0 -16.2 C-4.9 -13.0 -6.0 -3.6 0 0Z" fill="url(#oCovert)" stroke="#a89a84" stroke-width=".6"/></g>
<g transform="translate(29.7 34.1) rotate(-152.0)"><path d="M0 0 C6.6 -2.9 7.0 -11.7 0 -16.2 C-4.9 -13.0 -6.0 -3.6 0 0Z" fill="url(#oCovert)" stroke="#a89a84" stroke-width=".6"/></g>
<g transform="translate(21.8 37.6) rotate(-142.0)"><path d="M0 0 C6.6 -2.9 7.0 -11.7 0 -16.2 C-4.9 -13.0 -6.0 -3.6 0 0Z" fill="url(#oCovert)" stroke="#a89a84" stroke-width=".6"/></g>
<g transform="translate(14.2 42.1) rotate(-132.0)"><path d="M0 0 C6.6 -2.9 7.0 -11.7 0 -16.2 C-4.9 -13.0 -6.0 -3.6 0 0Z" fill="url(#oCovert)" stroke="#a89a84" stroke-width=".6"/></g>
<g transform="translate(7.0 47.7) rotate(-122.0)"><path d="M0 0 C6.6 -2.9 7.0 -11.7 0 -16.2 C-4.9 -13.0 -6.0 -3.6 0 0Z" fill="url(#oCovert)" stroke="#a89a84" stroke-width=".6"/></g>
<g transform="translate(0.1 54.4) rotate(-112.0)"><path d="M0 0 C6.6 -2.9 7.0 -11.7 0 -16.2 C-4.9 -13.0 -6.0 -3.6 0 0Z" fill="url(#oCovert)" stroke="#a89a84" stroke-width=".6"/></g>
<g transform="translate(44.0 32.0) rotate(-80.0)"><path d="M0 0 C4.8 -3.6 5.0 -14.4 0 -20.0 C-3.5 -16.0 -4.2 -4.4 0 0Z" fill="url(#oCovert)" stroke="#a89a84" stroke-width=".6"/></g>
<g transform="translate(44.0 32.0) rotate(-62.0)"><path d="M0 0 C4.8 -4.3 5.0 -17.3 0 -24.0 C-3.5 -19.2 -4.2 -5.3 0 0Z" fill="url(#oCovert)" stroke="#a89a84" stroke-width=".6"/></g>
<g transform="translate(44.0 32.0) rotate(-44.0)"><path d="M0 0 C4.8 -3.2 5.0 -13.0 0 -18.0 C-3.5 -14.4 -4.2 -4.0 0 0Z" fill="url(#oCovert)" stroke="#a89a84" stroke-width=".6"/></g>
<path d="M42 30 Q16 34 -4 58" stroke="#b9ad98" stroke-width="9" stroke-linecap="round" fill="none"/><path d="M42 30 Q16 34 -4 58" stroke="url(#oBone)" stroke-width="7" stroke-linecap="round" fill="none"/><path d="M41 28 Q15 31.5 -4 55.5" stroke="#ffffff" stroke-width="2" stroke-linecap="round" fill="none" opacity=".9"/>
</g>
"""

const WING_SHOULDER := Vector2(84.00, 158.00)
const WING_WRIST := Vector2(49.79, 73.30)

const WINGS := WING_OUTER + WING_INNER + '<g transform="translate(200 0) scale(-1 1)">' + WING_OUTER + WING_INNER + "</g>"

const ANGEL := """
<path d="M76 26 Q100 38 124 26" stroke="url(#oGold)" stroke-width="3.6" fill="none"/>
<path d="M80 28.5 Q100 37 120 28.5" stroke="#fff6d0" stroke-width="1" fill="none" opacity=".8"/>
"""

## Verdant Knight: a tattered leather loincloth (the checked cloth is hidden
## by the outfit's "swap"), a plain leather belt with an iron ring buckle, and
## a woody vine wound round his left arm (viewer's right, x 138..156) that
## runs up under the pauldron, and a satchel slung across him to his right hip
## (the vine and strap are masked by the pauldrons so they pass beneath them).
const VERDANT := """
<defs>
<linearGradient id="oHide" x1="0" y1="0" x2="1" y2="0"><stop offset="0" stop-color="#4a3018"/><stop offset=".3" stop-color="#7a5532"/><stop offset=".55" stop-color="#6b4a2b"/><stop offset="1" stop-color="#3a2512"/></linearGradient>
<linearGradient id="oStrap" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#6e4c2c"/><stop offset="1" stop-color="#3e2814"/></linearGradient>
<linearGradient id="oWood" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#8a6a40"/><stop offset="1" stop-color="#4e3a1e"/></linearGradient>
</defs>
<path d="M86 194 Q100 199 114 194 Q117 212 119 229 L117 239 L113.5 232 L110 243 L106 234 L102 240 L98.5 233 L94 242 L90.5 234 L86 239 L83 232 L81 236 Q82 213 86 194Z" fill="url(#oHide)"/>
<path d="M86 194 Q100 199 114 194 Q117 212 119 229 L117 239 L113.5 232 L110 243 L106 234 L102 240 L98.5 233 L94 242 L90.5 234 L86 239 L83 232 L81 236 Q82 213 86 194Z" fill="url(#vert)"/>
<path d="M93 203 Q92 220 91 236 M106 203 Q108 220 109 238" stroke="#2e1d0e" stroke-width="1.4" fill="none" opacity=".5"/>
<path d="M100 202 Q100 220 101 234" stroke="#a07548" stroke-width="1" fill="none" opacity=".4"/>
<path d="M89 214 l3 1.5 M108 221 l3 -1 M96 227 l2.5 1" stroke="#2e1d0e" stroke-width="1" opacity=".6"/>
<circle cx="103" cy="216" r="1.6" fill="#2e1d0e" opacity=".55"/>
<path d="M64.8 183 Q100 198 135.2 183 L135.7 192 Q100 207 64.3 192Z" fill="url(#oStrap)"/>
<path d="M64.8 183 Q100 198 135.2 183 L135.7 192 Q100 207 64.3 192Z" fill="url(#vert)"/>
<path d="M65 183.6 Q100 198.6 135 183.6" stroke="#8a6440" stroke-width=".8" fill="none" opacity=".7"/>
<ellipse cx="100" cy="195" rx="5" ry="5.5" fill="none" stroke="#3a3740" stroke-width="2.2"/>
<ellipse cx="100" cy="195" rx="5" ry="5.5" fill="none" stroke="#6c6676" stroke-width=".8"/>
<path d="M104.5 194.5 L111 197.5 L110 201.5 L103 198" fill="#5a3c20"/>
<mask id="oUnder" maskUnits="userSpaceOnUse" x="20" y="100" width="160" height="152"><rect x="20" y="100" width="160" height="152" fill="#fff"/><ellipse cx="144" cy="143" rx="21" ry="15"/><path d="M124 150 Q144 140 163 150 Q161 158 144 158 Q126 158 124 150Z"/><ellipse cx="56" cy="143" rx="21" ry="15"/><path d="M76 150 Q56 140 37 150 Q39 158 56 158 Q74 158 76 150Z"/></mask>
<g mask="url(#oUnder)">
<path d="M130 146 Q118 188 80 189" stroke="#2e1d0e" stroke-width="5" fill="none"/>
<path d="M130 145 Q118 187 80 188" stroke="url(#oStrap)" stroke-width="3.8" fill="none"/>
<path d="M129.5 144 Q117.5 185.5 80 186.6" stroke="#9a7048" stroke-width=".7" fill="none" stroke-dasharray="1.6 1.6" opacity=".8"/>
<g fill="none" stroke-linecap="round">
<path d="M146 148 Q140 152 137.5 159" stroke="#4e3a1e" stroke-width="3.2"/>
<path d="M137.5 159 Q147 155 156.5 163" stroke="url(#oWood)" stroke-width="3.6"/>
<path d="M137.5 171 Q147 167 156.5 175" stroke="url(#oWood)" stroke-width="3.6"/>
<path d="M137.5 182 Q147 178 156.5 186" stroke="url(#oWood)" stroke-width="3.4"/>
<path d="M137.5 159 Q147 155 156.5 163 M137.5 171 Q147 167 156.5 175 M137.5 182 Q147 178 156.5 186" stroke="#b08a58" stroke-width=".9" opacity=".6" transform="translate(0 -1)"/>
<path d="M156.5 163 Q158 167 156.8 170 M156.5 175 Q158 179 156.8 181" stroke="#3a2a14" stroke-width="2.6"/>
</g>
<g fill="#3f8a34" stroke="#235a1e" stroke-width=".6">
<path d="M139 170 Q132 167 131 161 Q137 163 139 170Z"/>
<path d="M151 178 Q156 172 161 174 Q157 179 151 178Z"/>
<path d="M140 183 Q134 187 133 192 Q139 189 140 183Z"/>
</g>
<g stroke="#6fbf5a" stroke-width=".6" fill="none" opacity=".8"><path d="M138.5 169 Q134.5 166 131.5 162"/><path d="M152 177.5 Q156 174.5 160 174.2"/><path d="M139.5 184 Q136 187 133.5 191.5"/></g>
</g>
<path d="M65 191 L89 191 L90.5 213 Q77 217 63.5 213Z" fill="url(#oHide)"/>
<path d="M65 191 L89 191 L90.5 213 Q77 217 63.5 213Z" fill="url(#vert)"/>
<path d="M66 193.5 L66 211 M88 193.5 L89 211" stroke="#2e1d0e" stroke-width=".7" stroke-dasharray="1.6 1.4" opacity=".7"/>
<path d="M64 189.5 Q77 186 90 189.5 L89.5 202 Q77 206 64.5 202Z" fill="url(#oStrap)"/>
<path d="M64 189.5 Q77 186 90 189.5" stroke="#8a6440" stroke-width=".8" fill="none"/>
<path d="M64.5 202 Q77 206 89.5 202" stroke="#2e1d0e" stroke-width="1" fill="none" opacity=".7"/>
<rect x="74.5" y="200" width="5" height="6.5" rx="1" fill="none" stroke="#3a3740" stroke-width="1.6"/>
<path d="M77 196 L77 206" stroke="#4a3018" stroke-width="2.2"/>
<circle cx="88" cy="189.5" r="2" fill="none" stroke="#3a3740" stroke-width="1.4"/>
"""

## Mistwalker: a pale wool hooded cloak over his armour. The hood (with a
## hole for his face; dark inside, MIST_BACK, with only the flame's core
## glowing in it, as the outer flame is hidden by "swap") and a mantle cover the head flame and shoulders, robe
## panels hang either side of the chest grille down past the knees, cinched
## with a blue cord; the cloak's back shows behind him (MIST_BACK). The
## mantle and robe are masked by the pauldrons so they pass beneath them; the
## checked cloth and brass buckle are hidden by the outfit's "swap".
const MIST_BACK := """
<defs><linearGradient id="oCloakB" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#9aa2bc"/><stop offset="1" stop-color="#4f5772"/></linearGradient>
<radialGradient id="oHaze" cx="100" cy="100" r="34" gradientUnits="userSpaceOnUse"><stop offset="0" stop-color="#b4bfea" stop-opacity=".7"/><stop offset=".55" stop-color="#7886c4" stop-opacity=".3"/><stop offset="1" stop-color="#4c5690" stop-opacity="0"/></radialGradient>
<radialGradient id="oGhost" cx=".5" cy=".75" r=".75"><stop offset="0" stop-color="#ffffff"/><stop offset=".5" stop-color="#dfe4f8"/><stop offset="1" stop-color="#a6b2e4" stop-opacity=".6"/></radialGradient></defs>
<path d="M100 48 C123 48 134 70 134 94 C134 114 122 128 100 128 C78 128 66 114 66 94 C66 70 77 48 100 48Z" fill="#141a2e"/>
<ellipse cx="100" cy="100" rx="34" ry="30" fill="url(#oHaze)"/>
<path d="M56 132 Q34 160 32 200 Q30 230 24 248 Q44 244 62 249 Q80 244 100 249 Q120 244 138 249 Q156 244 176 248 Q170 230 168 200 Q166 160 144 132Z" fill="url(#oCloakB)"/>
<path d="M44 170 Q38 210 34 244 M156 170 Q162 210 166 244" stroke="#3e4560" stroke-width="1.4" fill="none" opacity=".5"/>
"""

const MIST := """
<defs>
<linearGradient id="oWool" x1="0" y1="0" x2="1" y2="0"><stop offset="0" stop-color="#8d95ad"/><stop offset=".2" stop-color="#c9cfdd"/><stop offset=".45" stop-color="#eef1f7"/><stop offset=".75" stop-color="#c2c8d8"/><stop offset="1" stop-color="#7d86a0"/></linearGradient>
<radialGradient id="oHoodIn" cx="100" cy="96" r="40" gradientUnits="userSpaceOnUse"><stop offset="0" stop-color="#1c2238" stop-opacity="0"/><stop offset=".6" stop-color="#1c2238" stop-opacity="0"/><stop offset="1" stop-color="#0c1020" stop-opacity=".85"/></radialGradient>
<linearGradient id="oNeck" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#141a2e" stop-opacity="0"/><stop offset=".45" stop-color="#141a2e" stop-opacity=".9"/><stop offset="1" stop-color="#141a2e"/></linearGradient>
<linearGradient id="oCord" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#6f80c8"/><stop offset="1" stop-color="#2e3870"/></linearGradient>
<mask id="oMistUnder" maskUnits="userSpaceOnUse" x="20" y="100" width="160" height="152"><rect x="20" y="100" width="160" height="152" fill="#fff"/><ellipse cx="144" cy="143" rx="21" ry="15"/><path d="M124 150 Q144 140 163 150 Q161 158 144 158 Q126 158 124 150Z"/><ellipse cx="56" cy="143" rx="21" ry="15"/><path d="M76 150 Q56 140 37 150 Q39 158 56 158 Q74 158 76 150Z"/></mask>
</defs>
<g mask="url(#oMistUnder)">
<path d="M62 146 Q74 152 87 150 L89 188 L96 196 Q96 222 95 245 Q86 248 78 245 Q69 249 60 246 Q59 216 64 194 Q61 168 62 146Z" fill="url(#oWool)"/><path d="M62 146 Q74 152 87 150 L89 188 L96 196 Q96 222 95 245 Q86 248 78 245 Q69 249 60 246 Q59 216 64 194 Q61 168 62 146Z" fill="url(#vert)"/>
<path d="M138 146 Q126 152 113 150 L111 188 L104 196 Q104 222 105 245 Q114 248 122 245 Q131 249 140 246 Q141 216 136 194 Q139 168 138 146Z" fill="url(#oWool)"/><path d="M138 146 Q126 152 113 150 L111 188 L104 196 Q104 222 105 245 Q114 248 122 245 Q131 249 140 246 Q141 216 136 194 Q139 168 138 146Z" fill="url(#vert)"/>
<path d="M87 150 L89 188 L96 196 Q96 222 95 245 M113 150 L111 188 L104 196 Q104 222 105 245" stroke="#6a7290" stroke-width="1.2" fill="none" opacity=".7"/>
<path d="M74 200 Q73 222 71 246 M84 200 Q85 222 86 246 M126 200 Q127 222 129 246 M116 200 Q115 222 114 246" stroke="#7d86a0" stroke-width="1.6" fill="none" opacity=".55"/>
<path d="M70 156 Q72 172 74 186 M130 156 Q128 172 126 186" stroke="#7d86a0" stroke-width="1.4" fill="none" opacity=".5"/>
<path d="M56 132 Q100 144 144 132 Q158 140 162 158 Q136 164 118 152 Q100 146 82 152 Q64 164 38 158 Q42 140 56 132Z" fill="url(#oWool)"/><path d="M56 132 Q100 144 144 132 Q158 140 162 158 Q136 164 118 152 Q100 146 82 152 Q64 164 38 158 Q42 140 56 132Z" fill="url(#vert)"/>
<path d="M82 152 Q100 146 118 152" stroke="#6a7290" stroke-width="1.2" fill="none" opacity=".6"/>
</g>
<path d="M63 185 Q100 200 137 185" stroke="#1f2550" stroke-width="5.4" fill="none" stroke-linecap="round"/>
<path d="M63 185 Q100 200 137 185" stroke="url(#oCord)" stroke-width="4" fill="none" stroke-linecap="round"/>
<path d="M63 185 Q100 200 137 185" stroke="#a9b6ef" stroke-width="1.2" fill="none" stroke-dasharray="2 2.4" opacity=".7"/>
<circle cx="90" cy="194" r="3.6" fill="url(#oCord)" stroke="#1f2550" stroke-width="1"/>
<path d="M89 197 Q86 210 88 224 M92 197 Q94 212 92 228" stroke="url(#oCord)" stroke-width="2.4" fill="none" stroke-linecap="round"/>
<path d="M88 224 l-1.6 4 M88 224 l0 4.5 M88 224 l1.6 4 M92 228 l-1.6 4 M92 228 l0 4.5 M92 228 l1.6 4" stroke="#4a5aa0" stroke-width="1" stroke-linecap="round"/>
<path d="M108 14 C134 24 152 52 153 84 C154 110 148 128 136 138 Q122 144 100 144 Q78 144 64 138 C52 128 46 110 47 84 C48 52 72 20 108 14Z M100 48 C123 48 134 70 134 94 C134 114 122 128 100 128 C78 128 66 114 66 94 C66 70 77 48 100 48Z" fill="url(#oWool)" fill-rule="evenodd"/>
<path d="M108 14 C134 24 152 52 153 84 C154 110 148 128 136 138 Q122 144 100 144 Q78 144 64 138 C52 128 46 110 47 84 C48 52 72 20 108 14Z M100 48 C123 48 134 70 134 94 C134 114 122 128 100 128 C78 128 66 114 66 94 C66 70 77 48 100 48Z" fill="url(#vert)" fill-rule="evenodd"/>
<path d="M100 48 C123 48 134 70 134 94 C134 114 122 128 100 128 C78 128 66 114 66 94 C66 70 77 48 100 48Z" fill="url(#oHoodIn)"/>
<path d="M66 106 Q100 118 134 106 L134 112 C130 122 118 128 100 128 C82 128 70 122 66 112Z" fill="url(#oNeck)"/>
<path d="M100 48 C123 48 134 70 134 94 C134 114 122 128 100 128 C78 128 66 114 66 94 C66 70 77 48 100 48Z" stroke="#6a7290" stroke-width="2.4" fill="none"/>
<path d="M100 45 C126 45 137 70 137 94 C137 116 124 131 100 131" stroke="#f4f6fb" stroke-width="2" fill="none" opacity=".7"/>
<path d="M108 16 Q105 30 100 44" stroke="#8d95ad" stroke-width="1.4" fill="none" opacity=".7"/>
<path d="M58 80 Q57 108 66 132 M142 76 Q146 106 136 134" stroke="#7d86a0" stroke-width="1.6" fill="none" opacity=".5"/>
"""

const OVERLAYS := {"helm": HELM, "robes": ROBES, "angel": ANGEL, "verdant": VERDANT, "mist": MIST}
## Drawn just after </defs>, behind everything. RIGGED is the same without
## the parts char_unit.gd animates itself.
const UNDERLAYS := {"angel": ANGEL_BACK + WINGS, "mist": MIST_BACK}
const RIGGED := {"angel": ANGEL_BACK}


## One wing piece as a whole SVG on the wide canvas, for its own sprite.
static func wing_piece(part: String) -> String:
	return '<svg xmlns="http://www.w3.org/2000/svg" width="280" height="252" viewBox="-40 0 280 252">' + WING_DEFS + part + "</svg>"
