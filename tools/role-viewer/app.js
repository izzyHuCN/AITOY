'use strict';
const fragment=new URLSearchParams(location.hash.slice(1));
const fresh=fragment.get('access_token');
if(fresh){sessionStorage.setItem('aitoy-view-token',fresh);history.replaceState(null,'',location.pathname);}
const token=sessionStorage.getItem('aitoy-view-token')||'';
const list=document.getElementById('roles'),detail=document.getElementById('detail'),count=document.getElementById('count'),notice=document.getElementById('notice');
let roles=[],selected='',generation=0;
function node(tag,text,cls){const n=document.createElement(tag);if(text!==undefined)n.textContent=text;if(cls)n.className=cls;return n;}
async function api(path){const r=await fetch(path,{headers:{Authorization:'Bearer '+token},cache:'no-store'});const data=await r.json();if(!r.ok)throw new Error(data.error||'读取失败');return data;}
function render(){const q=document.getElementById('search').value.trim().toLowerCase();const shown=roles.filter(r=>[r.name,r.id,r.language].join(' ').toLowerCase().includes(q));list.replaceChildren();count.textContent=`显示 ${shown.length} / 共 ${roles.length} 条云端角色`;
for(const r of shown){const b=node('button',undefined,'role'+(r.id===selected?' selected':''));b.type='button';b.append(node('strong',r.name||r.id),node('small',`${r.language||'未标注语言'} · 设备 ${r.devices} · ${r.prompt_length} 字`),node('small',r.id));b.addEventListener('click',()=>loadRole(r.id));list.append(b);}}
async function loadRole(id){const mine=++generation;selected=id;render();detail.replaceChildren(node('p','正在读取角色介绍…','meta'));notice.textContent='';try{const {role:r}=await api('/api/role?id='+encodeURIComponent(id));if(mine!==generation)return;detail.replaceChildren(node('h2',r.name||r.id),node('p',`${r.id} · ${r.language||'未标注语言'}`,'meta'),node('h3','角色介绍'),node('div',r.prompt||'该角色尚未填写角色介绍。','prompt'),node('h3','配置标识'));
const dl=node('dl');for(const [key,label] of [['voice','声音'],['asr','语音识别'],['llm','对话模型'],['tts','语音合成'],['memory_model','记忆模型']])dl.append(node('dt',label),node('dd',r[key]||'未配置'));detail.append(dl);}catch(e){if(mine!==generation)return;detail.replaceChildren(node('p','未能读取角色介绍。'));notice.textContent=e.message;}}
document.getElementById('search').addEventListener('input',render);
api('/api/roles').then(data=>{roles=data.roles;render();}).catch(e=>{count.textContent='连接失败';notice.textContent=e.message;});
