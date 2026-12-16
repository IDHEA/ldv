const STORAGE_KEY = 'lc-inventory-v1';
const ACCOUNT_KEY = 'lc-inventory-account-v1';
const SESSION_KEY = 'lc-inventory-session-v1';
const starterItems = [];
let items = loadItems();
let toastTimer;
const $ = id => document.getElementById(id);
const dialog = $('itemDialog');

function loadItems(){
  try { const value=localStorage.getItem(STORAGE_KEY); return value===null ? starterItems : JSON.parse(value); }
  catch { return starterItems; }
}
function persist(){ localStorage.setItem(STORAGE_KEY,JSON.stringify(items)); }
function escapeHTML(value=''){return String(value).replace(/[&<>"']/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));}
function iconFor(category){return ({Computers:'▣',Networking:'⌁',Peripherals:'⌨','Office supplies':'▤',Software:'◈',Other:'□'})[category]||'▦';}
function uniqueValues(key){return [...new Set(items.map(item=>item[key]).filter(Boolean))].sort((a,b)=>a.localeCompare(b));}
function setOptions(select,values,allLabel){const old=select.value;select.innerHTML=`<option value="">${allLabel}</option>`+values.map(value=>`<option value="${escapeHTML(value)}">${escapeHTML(value)}</option>`).join('');if(values.includes(old))select.value=old;}
function render(){
  const query=$('searchInput').value.trim().toLowerCase(), category=$('categoryFilter').value, location=$('locationFilter').value;
  setOptions($('categoryFilter'),uniqueValues('category'),'All categories');
  setOptions($('locationFilter'),uniqueValues('location'),'All locations');
  $('locationsList').innerHTML=uniqueValues('location').map(value=>`<option value="${escapeHTML(value)}"></option>`).join('');
  const filtered=items.filter(item=>(!category||item.category===category)&&(!location||item.location===location)&&(!query||[item.name,item.category,item.location,item.notes].some(value=>String(value||'').toLowerCase().includes(query)))).sort((a,b)=>a.name.localeCompare(b.name));
  $('totalItems').textContent=items.reduce((sum,item)=>sum+Number(item.quantity||0),0).toLocaleString();
  $('typeCount').textContent=items.length.toLocaleString(); $('lowStock').textContent=items.filter(item=>Number(item.quantity)<=2).length.toLocaleString(); $('locationCount').textContent=uniqueValues('location').length.toLocaleString(); $('navCount').textContent=items.length;
  $('resultCount').textContent=`${filtered.length} ${filtered.length===1?'item':'items'}`;
  $('inventoryBody').innerHTML=filtered.map(item=>`<tr><td><div class="item-cell"><span class="item-symbol">${iconFor(item.category)}</span><div><div class="item-name">${escapeHTML(item.name)}</div>${item.notes?`<div class="item-notes">${escapeHTML(item.notes)}</div>`:''}</div></div></td><td><span class="category-pill">${escapeHTML(item.category)}</span></td><td>${escapeHTML(item.location)}</td><td><span class="quantity">${Number(item.quantity).toLocaleString()}</span></td><td><span class="status ${Number(item.quantity)<=2?'low':'ok'}">${Number(item.quantity)<=2?'Low stock':'In stock'}</span></td><td><div class="row-actions"><button class="icon-button" data-edit="${escapeHTML(item.id)}" aria-label="Edit ${escapeHTML(item.name)}" title="Edit">✎</button><button class="icon-button" data-delete="${escapeHTML(item.id)}" aria-label="Delete ${escapeHTML(item.name)}" title="Delete">×</button></div></td></tr>`).join('');
  $('emptyState').classList.toggle('show',filtered.length===0); $('inventoryBody').parentElement.style.display=filtered.length?'table':'none';
}
function openForm(item){
  $('itemForm').reset(); $('formError').textContent=''; $('itemId').value=item?.id||''; $('dialogTitle').textContent=item?'Edit item':'Add item';
  $('itemName').value=item?.name||''; $('itemCategory').value=item?.category||''; $('itemQuantity').value=item?.quantity??1; $('itemLocation').value=item?.location||''; $('itemNotes').value=item?.notes||'';
  dialog.showModal(); $('itemName').focus();
}
function closeForm(){dialog.close();}
function showToast(message){const toast=$('toast');toast.textContent=message;toast.classList.add('show');clearTimeout(toastTimer);toastTimer=setTimeout(()=>toast.classList.remove('show'),2400);}
function saveItem(event){
  event.preventDefault(); const id=$('itemId').value; const name=$('itemName').value.trim(), category=$('itemCategory').value, location=$('itemLocation').value.trim(), quantity=Number($('itemQuantity').value), notes=$('itemNotes').value.trim();
  if(!name||!category||!location||!Number.isInteger(quantity)||quantity<0){$('formError').textContent='Enter a name, category, location, and whole number quantity.';return;}
  if(id){items=items.map(item=>item.id===id?{...item,name,category,location,quantity,notes}:item);showToast('Inventory item updated.');}
  else{items.push({id:crypto.randomUUID?crypto.randomUUID():String(Date.now()),name,category,location,quantity,notes});showToast('Inventory item added.');}
  persist(); closeForm(); render();
}
function makeCSV(){
  const rows=[['Item','Category','Location','Quantity','Notes'],...items.map(i=>[i.name,i.category,i.location,i.quantity,i.notes||''])];
  return rows.map(row=>row.map(value=>`"${String(value).replace(/"/g,'""')}"`).join(',')).join('\r\n');
}
function downloadCSV(){
  const csv=makeCSV();
  const link=document.createElement('a');link.href=URL.createObjectURL(new Blob([csv],{type:'text/csv;charset=utf-8'}));link.download='lc-inventory.csv';link.click();URL.revokeObjectURL(link.href);showToast('Inventory exported as CSV.');
}
async function exportCSV(){
  if(!items.length){showToast('There are no items to export yet.');return;}
  downloadCSV();
}
async function shareInventory(){
  if(!items.length){showToast('Add an item before sharing your inventory.');return;}
  const file=new File([makeCSV()],'lc-inventory.csv',{type:'text/csv'});
  if(navigator.share&&navigator.canShare&&navigator.canShare({files:[file]})){
    try{await navigator.share({title:'LC Inventory',text:'Company inventory list',files:[file]});}
    catch(error){if(error.name!=='AbortError')showToast('Sharing was not available. Try Export instead.');}
  }else{
    downloadCSV();
    showToast('CSV downloaded. Attach it to a message to share.');
  }
}
$('today').textContent=new Intl.DateTimeFormat(undefined,{weekday:'short',month:'short',day:'numeric'}).format(new Date());
function showAuthMode(setup){
  $('authNameField').hidden=!setup; $('authName').required=setup;
  $('authEyebrow').textContent=setup?'FIRST TIME SETUP':'LOCAL ACCOUNT';
  $('authTitle').textContent=setup?'Create your account':'Sign in';
  $('authDescription').textContent=setup?'Create the account used to open LC Inventory on this device.':'Sign in to open your inventory on this device.';
  $('authSubmit').textContent=setup?'Create account':'Sign in';
  $('authPassword').autocomplete=setup?'new-password':'current-password';
}
function setAuthenticated(){sessionStorage.setItem(SESSION_KEY,'1');document.body.classList.add('is-authenticated');}
function bytesToHex(bytes){return Array.from(bytes,byte=>byte.toString(16).padStart(2,'0')).join('');}
async function passwordHash(password,salt){
  const material=await crypto.subtle.importKey('raw',new TextEncoder().encode(password),'PBKDF2',false,['deriveBits']);
  const bits=await crypto.subtle.deriveBits({name:'PBKDF2',salt,iterations:210000,hash:'SHA-256'},material,256);
  return bytesToHex(new Uint8Array(bits));
}
async function submitAuth(event){
  event.preventDefault(); $('authError').textContent='';
  const isSetup=!localStorage.getItem(ACCOUNT_KEY),email=$('authEmail').value.trim().toLowerCase(),password=$('authPassword').value;
  try{
    if(!crypto.subtle)throw new Error('Open this app in a modern browser to use account sign-in.');
    if(isSetup){
      const salt=crypto.getRandomValues(new Uint8Array(16)),hash=await passwordHash(password,salt);
      localStorage.setItem(ACCOUNT_KEY,JSON.stringify({name:$('authName').value.trim(),email,salt:bytesToHex(salt),hash}));
      setAuthenticated(); showToast('Account created on this device.');
    }else{
      const account=JSON.parse(localStorage.getItem(ACCOUNT_KEY));
      const salt=Uint8Array.from(account.salt.match(/../g),part=>parseInt(part,16));
      if(email!==account.email||await passwordHash(password,salt)!==account.hash){$('authError').textContent='Email or password is incorrect.';return;}
      setAuthenticated();
    }
  }catch(error){$('authError').textContent=error.message||'Could not save the account in this browser.';}
}
function initializeAuth(){
  const setup=!localStorage.getItem(ACCOUNT_KEY); showAuthMode(setup);
  if(!setup&&sessionStorage.getItem(SESSION_KEY)==='1')document.body.classList.add('is-authenticated');
}
$('authForm').addEventListener('submit',submitAuth);
$('logoutButton').addEventListener('click',()=>{sessionStorage.removeItem(SESSION_KEY);document.body.classList.remove('is-authenticated');$('authForm').reset();showAuthMode(false);});
$('addButton').addEventListener('click',()=>openForm());$('emptyAddButton').addEventListener('click',()=>openForm());$('closeDialog').addEventListener('click',closeForm);$('cancelButton').addEventListener('click',closeForm);$('itemForm').addEventListener('submit',saveItem);$('searchInput').addEventListener('input',render);$('categoryFilter').addEventListener('change',render);$('locationFilter').addEventListener('change',render);$('exportButton').addEventListener('click',exportCSV);$('shareButton').addEventListener('click',shareInventory);
$('inventoryBody').addEventListener('click',event=>{const edit=event.target.closest('[data-edit]'),remove=event.target.closest('[data-delete]');if(edit){openForm(items.find(item=>item.id===edit.dataset.edit));}if(remove){const item=items.find(entry=>entry.id===remove.dataset.delete);if(item&&confirm(`Delete “${item.name}” from inventory?`)){items=items.filter(entry=>entry.id!==item.id);persist();render();showToast('Inventory item deleted.');}}});
render();
initializeAuth();
