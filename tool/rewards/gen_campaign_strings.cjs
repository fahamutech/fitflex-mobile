const fs=require('fs');const path=require('path');
const root=process.argv[2];const out=process.argv[3];
function load(f,exp){let s=fs.readFileSync(path.join(root,'src/lib',f),'utf8');
  s=s.replace(/^import .*$/mg,'').replace(/const (en|sw)\s*:[^=]*=/g,'const $1 =').replace(/ as const/g,'');
  s=s.replace(/export const \w+\s*=\s*\{\s*en,\s*sw\s*\};?/,'module.exports={en,sw};');
  const m=new module.constructor();m._compile(s,f+'.js');return m.exports;}
const all={en:{},sw:{}};
for(const f of ['i18n-loyalty-campaigns.ts','i18n-loyalty-lifecycle.ts','i18n-loyalty-operations.ts']){const m=load(f);Object.assign(all.en,m.en);Object.assign(all.sw,m.sw);}
const p=load('i18n-loyalty-partner.ts');
for(const k of Object.keys(p.en)) if(k.startsWith('om.staff.')){all.en[k]=p.en[k];all.sw[k]=p.sw[k];}
// The app is not a browser: the same wording, naming the phone instead.
const APP=[['in this browser','on this phone'],['Refresh the page.','Open the campaign again.'],['kwenye kivinjari hiki','kwenye simu hii'],['Onyesha upya ukurasa.','Fungua kampeni tena.'],
  // The app shows Tanzanian shillings as TSh everywhere (test/currency_display_test.dart).
  ['TZS','TSh']];
for(const m of [all.en,all.sw]) for(const k of Object.keys(m)) for(const [x,y] of APP) m[k]=m[k].split(x).join(y);
const q=v=>JSON.stringify(v).replace(/\$/g,'\\$');
let d=`// GENERATED from fitflex-portal (i18n-loyalty-campaigns/-lifecycle/-operations, om.staff.*) by
// tool/rewards/gen_campaign_strings.cjs <portal dir> <this file>. Do not edit by hand:
// change the wording in the portal or in partner_campaign_strings_extra.dart.
// Swahili: complete DRAFT, awaiting native Tanzanian review (parent docs/i18n/rewards-m7-localisation-register.md).
// ignore_for_file: prefer_single_quotes, lines_longer_than_80_chars

const Map<String, String> kCampaignStringsEn = {\n`;
for(const k of Object.keys(all.en)) d+=`  ${q(k)}: ${q(all.en[k])},\n`;
d+=`};\n\nconst Map<String, String> kCampaignStringsSw = {\n`;
for(const k of Object.keys(all.en)){ if(all.sw[k]==null) throw new Error('no sw '+k); d+=`  ${q(k)}: ${q(all.sw[k])},\n`;}
d+='};\n';fs.writeFileSync(out,d);console.log(Object.keys(all.en).length,'keys');
