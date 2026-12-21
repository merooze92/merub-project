const {test,after} = require("node:test");
const assert = require("node:assert/strict");
const sharp = require("sharp");
if (!process.env.FIRESTORE_EMULATOR_HOST || process.env.GCLOUD_PROJECT !== "demo-lifesync") {
  throw new Error("Run only against demo-lifesync with the Firestore emulator");
}
process.env.GEMINI_API_KEY="test-only";
const api = require("./index");
const db = require("firebase-admin/firestore").getFirestore();
const auth = {uid:"user-a"};
const ref = db.doc("users/user-a/appData/snapshot");
const original = global.fetch;
let body, output;
global.fetch = async (url,opts) => {
  if(!String(url).startsWith("https://generativelanguage.googleapis.com/")) return original(url,opts);
  body = JSON.parse(opts.body);
  return new Response(JSON.stringify({candidates:[{finishReason:"STOP",content:{parts:[{text:output}]}}]}));
};
after(async()=>{global.fetch=original;await db.terminate();});
test("requires authentication and valid history",async()=>{
  await assert.rejects(api.lifesyncAssistant.run({data:{}}),{code:"unauthenticated"});
  await assert.rejects(api.lifesyncOutfit.run({data:{}}),{code:"unauthenticated"});
  await assert.rejects(api.lifesyncAssistant.run({auth,data:{message:"help",history:["odd"]}}),{code:"invalid-argument"});
});
test("travel and outfit follow-ups use caller context only",async()=>{
  await ref.set({profile:{displayName:"A",email:"private@example.com"}});
  await db.doc("users/user-b/appData/snapshot").set({profile:{displayName:"Other account"}});
  output="fixture";
  const data={message:"What should I wear?",history:["Suggest a trip","Go to Lahore"]};
  assert.equal(await api.lifesyncAssistant.run({auth,data}),output);
  assert.deepEqual(body.contents.map(c=>c.role),["user","model","user"]);
  assert.equal(body.contents[1].parts[0].text,"Go to Lahore");
  assert.doesNotMatch(JSON.stringify(body),/Other account|private@example/);
});
test("wardrobe reassembles photos, rejects invented IDs and separates creative mode",async()=>{
  const image=(await sharp({create:{width:8,height:8,channels:3,background:"red"}}).png().toBuffer()).toString("base64");
  await ref.set({clothing:[{id:"shoe"},{id:"main"}]});
  for(const i of [1,0]) await ref.collection("clothingImages").doc(String(i)).set({itemId:"main",chunkIndex:i,chunk:i?image.slice(40):image.slice(0,40)});
  const data={itemId:"main",creative:false};
  const piece={name:"Shoes",id:"shoe",reason:"fixture",color:"#eeeEEE"};
  const result={style:"fixture",explanation:"fixture",pieces:[piece]};
  output=JSON.stringify(result);
  assert.deepEqual(await api.lifesyncOutfit.run({auth,data}),result);
  assert.equal(body.contents[0].parts[1].inlineData.mimeType,"image/jpeg");
  piece.id="unknown";
  output=JSON.stringify(result);
  await assert.rejects(api.lifesyncOutfit.run({auth,data}),{code:"internal"});
  data.creative=true;
  assert.deepEqual(await api.lifesyncOutfit.run({auth,data}),result);
  assert.equal(body.contents[0].parts.length,2);
  await assert.rejects(api.lifesyncOutfit.run({auth:{uid:"user-b"},data}),{code:"invalid-argument"});
});
test("device ownership and removal",async()=>{
  const data={token:"a".repeat(50),enabled:true};
  const id=await api.reminderDevice.run({auth,data});
  const device=db.doc("reminderDevices/"+id);
  data.enabled=false;
  await api.reminderDevice.run({auth:{uid:"user-b"},data});
  assert.equal((await device.get()).data().uid,auth.uid);
  await api.reminderDevice.run({auth,data});
  assert.equal((await device.get()).exists,false);
});
test("high-priority changes notify another device once, skip writer and completed tasks",async t=>{
  const messaging=require("firebase-admin/messaging").getMessaging();
  const send=t.mock.method(messaging,"send",async()=>"sent");
  const writerDevice=await api.reminderDevice.run({auth,data:{token:"b".repeat(50),enabled:true}});
  await api.reminderDevice.run({auth,data:{token:"c".repeat(50),enabled:true}});
  const before=await ref.get();
  await ref.set({writerDevice,notificationSettings:{enabled:true},tasks:[{id:"t",priority:"High",isCompleted:false}]});
  const after=await ref.get();
  const event={params:{uid:auth.uid},id:"change",data:{before,after}};
  await api.importantTask.run(event);
  await api.importantTask.run(event);
  assert.equal(send.mock.callCount(),1);
  assert.equal(send.mock.calls[0].arguments[0].token,"c".repeat(50));
  await ref.update({tasks:[{id:"t",priority:"High",isCompleted:true}]});
  await api.importantTask.run({...event,id:"later"});
  assert.equal(send.mock.callCount(),1);
});
test("unauthenticated database clients cannot read snapshots or push tokens",async()=>{
  for(const path of ["users/user-a/appData/snapshot","reminderDevices"]){
    const url="http://"+process.env.FIRESTORE_EMULATOR_HOST+"/v1/projects/demo-lifesync/databases/(default)/documents/"+path;
    assert.equal((await original(url)).status,403);
  }
});
