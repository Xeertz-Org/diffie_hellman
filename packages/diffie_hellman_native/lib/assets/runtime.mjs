/* OpenSSL 4.1.1, Emscripten 7.0.5, Dart 3.14.5. See third_party. */
async function createCrypto(moduleArg={}){var Module=moduleArg;var quit_=(status,toThrow)=>{throw toThrow};var _scriptName=import.meta.url;var scriptDirectory="";function locateFile(path){return scriptDirectory+path}var readAsync,readBinary;if(false,true){try{scriptDirectory=new URL(".",_scriptName).href}catch{}if(true)readBinary=url=>{var xhr=new XMLHttpRequest;xhr.open("GET",url,false);xhr.responseType="arraybuffer";xhr.send(null);return new Uint8Array(xhr.response)};readAsync=async url=>{var response=await fetch(url,{credentials:"same-origin"});if(response.ok)return response.arrayBuffer();throw new Error(response.status+" : "+response.url)}}console.log.bind(console);var err=console.error.bind(console);var wasmBinary;var ABORT=false;var EXITSTATUS;function getMemoryBuffer(){return wasmMemory.buffer}function updateMemoryViews(){if(HEAP8?.buffer?.resizable)return;var b=getMemoryBuffer();HEAP8=new Int8Array(b);Module["HEAPU8"]=HEAPU8=new Uint8Array(b);HEAPU32=new Uint32Array(b);HEAP64=new BigInt64Array(b)}function preRun(){}function initRuntime(){0;wasmExports["t"]()}function postRun(){}function abort(what){what=`Aborted(${what})`;err(what);ABORT=true;what+=". Build with -sASSERTIONS for more info.";throw new WebAssembly.RuntimeError(what)}var wasmBinaryFile;function findWasmBinary(){if(Module["locateFile"])return locateFile("crypto.wasm");return new URL("crypto.wasm",import.meta.url).href}function getBinarySync(file){if(file==wasmBinaryFile&&wasmBinary)return new Uint8Array(wasmBinary);if(readBinary)return readBinary(file);throw"both async and sync fetching of the wasm failed"}async function getWasmBinary(binaryFile){if(!wasmBinary)try{return await readAsync(binaryFile)}catch{}return getBinarySync(binaryFile)}async function instantiateArrayBuffer(binaryFile,imports){try{var binary=await getWasmBinary(binaryFile);var instance=await WebAssembly.instantiate(binary,imports);return instance}catch(reason){err(`failed to asynchronously prepare wasm: ${reason}`);abort(reason)}}async function instantiateAsync(binary,binaryFile,imports){if(!binary)try{var response=fetch(binaryFile,{credentials:"same-origin"});var instantiationResult=await WebAssembly.instantiateStreaming(response,imports);return instantiationResult}catch(reason){err(`wasm streaming compile failed: ${reason}`);err("falling back to ArrayBuffer instantiation")}return instantiateArrayBuffer(binaryFile,imports)}function getWasmImports(){var imports={a:wasmImports};return imports}class ExitStatus{name="ExitStatus";constructor(status){this.message=`Program terminated with exit(${status})`;this.status=status}}var HEAP8;var HEAPU8;var UTF8Decoder=new TextDecoder;var findStringEnd=(heapOrArray,idx,maxBytesToRead,ignoreNul)=>{var maxIdx=idx+maxBytesToRead;if(ignoreNul)return maxIdx;while(heapOrArray[idx]&&!(idx>=maxIdx))++idx;return idx};var UTF8ToString=(ptr,maxBytesToRead,ignoreNul)=>{if(!ptr)return"";var end=findStringEnd(HEAPU8,ptr,maxBytesToRead,ignoreNul);var rtn=UTF8Decoder.decode(HEAPU8.subarray(ptr,end));return rtn};var SYSCALLS={varargs:void 0,getStr(ptr){var ret=UTF8ToString(ptr);return ret}};var handleException=e=>{if(e instanceof ExitStatus||e=="unwind")return EXITSTATUS;quit_(0,e)};var keepRuntimeAlive=()=>true;var _proc_exit=code=>{EXITSTATUS=code;if(!keepRuntimeAlive())ABORT=true;quit_(0,new ExitStatus(code))};var maybeExit=()=>{if(!keepRuntimeAlive())try{_exit(EXITSTATUS)}catch(e){handleException(e)}};var callUserCallback=(func,...args)=>{if(ABORT)return;try{return func(...args)}catch(e){handleException(e)}finally{maybeExit()}};var timers=new Map;var _emscripten_get_now=()=>performance.now();var HEAP64;var bigintToI53Checked=num=>num<-9007199254740992||num>9007199254740992?NaN:Number(num);var checkWasiClock=clock_id=>clock_id>=0&&clock_id<=3;var _emscripten_date_now=()=>Date.now();var alignMemory=(size,alignment)=>Math.ceil(size/alignment)*alignment;var getHeapMax=()=>2147483648;var growMemory=size=>{var oldHeapSize=wasmMemory.buffer.byteLength;var pages=(size-oldHeapSize+65535)/65536|0;try{wasmMemory.grow(pages);updateMemoryViews();return 1}catch(e){}};var HEAPU32;var ENV={};var getExecutableName=()=>"./this.program";var getEnvStrings=()=>{if(!getEnvStrings.strings){var lang=(globalThis.navigator?.language??"C").replace("-","_")+".UTF-8";var env={USER:"web_user",LOGNAME:"web_user",PATH:"/",PWD:"/",HOME:"/home/web_user",LANG:lang,_:getExecutableName()};for(var x in ENV)if(ENV[x]===void 0)delete env[x];else env[x]=ENV[x];var strings=[];for(var x in env)strings.push(`${x}=${env[x]}`);getEnvStrings.strings=strings}return getEnvStrings.strings};var stringToUTF8Array=(str,heap,outIdx,maxBytesToWrite)=>{if(!(maxBytesToWrite>0))return 0;var startIdx=outIdx;var endIdx=outIdx+maxBytesToWrite-1;for(var i=0;i<str.length;++i){var u=str.codePointAt(i);if(u<=127){if(outIdx>=endIdx)break;heap[outIdx++]=u}else if(u<=2047){if(outIdx+1>=endIdx)break;heap[outIdx++]=192|u>>6;heap[outIdx++]=128|u&63}else if(u<=65535){if(outIdx+2>=endIdx)break;heap[outIdx++]=224|u>>12;heap[outIdx++]=128|u>>6&63;heap[outIdx++]=128|u&63}else{if(outIdx+3>=endIdx)break;heap[outIdx++]=240|u>>18;heap[outIdx++]=128|u>>12&63;heap[outIdx++]=128|u>>6&63;heap[outIdx++]=128|u&63;i++}}heap[outIdx]=0;return outIdx-startIdx};var stringToUTF8=(str,outPtr,maxBytesToWrite)=>stringToUTF8Array(str,HEAPU8,outPtr,maxBytesToWrite);var lengthBytesUTF8=str=>{var len=0;for(var i=0;i<str.length;++i){var u=str.codePointAt(i);if(u<=127)len++;else if(u<=2047)len+=2;else if(u<=65535)len+=3;else{len+=4;i++}}return len};var initRandomFill=()=>view=>(crypto.getRandomValues(view),0);var randomFill=view=>(randomFill=initRandomFill())(view);var _exit=status=>{EXITSTATUS=status;_proc_exit(status)};if(Module["wasmBinary"])wasmBinary=Module["wasmBinary"];var __emscripten_timeout,wasmMemory;function assignWasmExports(wasmExports){Module["_dh_param_size"]=wasmExports["u"];Module["_dh_extract_only"]=wasmExports["v"];Module["_dh_expand_only"]=wasmExports["w"];Module["_dh_keypair"]=wasmExports["x"];Module["_dh_public_key"]=wasmExports["y"];Module["_dh_openssl_version"]=wasmExports["z"];Module["_ERR_clear_error"]=wasmExports["A"];Module["_EVP_KEYEXCH_free"]=wasmExports["B"];Module["_EVP_KEYEXCH_fetch"]=wasmExports["C"];Module["_EVP_PKEY_derive_init"]=wasmExports["D"];Module["_EVP_PKEY_derive_set_peer"]=wasmExports["E"];Module["_EVP_PKEY_derive"]=wasmExports["F"];Module["_EVP_KDF_CTX_new"]=wasmExports["G"];Module["_EVP_KDF_CTX_free"]=wasmExports["H"];Module["_EVP_KDF_derive"]=wasmExports["I"];Module["_EVP_KDF_fetch"]=wasmExports["J"];Module["_EVP_KDF_free"]=wasmExports["K"];Module["_EVP_KEYMGMT_fetch"]=wasmExports["L"];Module["_EVP_KEYMGMT_free"]=wasmExports["M"];Module["_EVP_PKEY_free"]=wasmExports["N"];Module["_EVP_PKEY_new_raw_private_key_ex"]=wasmExports["O"];Module["_EVP_PKEY_new_raw_public_key_ex"]=wasmExports["P"];Module["_EVP_PKEY_get_raw_public_key"]=wasmExports["Q"];Module["_EVP_PKEY_get_octet_string_param"]=wasmExports["R"];Module["_EVP_PKEY_keygen_init"]=wasmExports["S"];Module["_EVP_PKEY_generate"]=wasmExports["T"];Module["_EVP_PKEY_fromdata_init"]=wasmExports["U"];Module["_EVP_PKEY_fromdata"]=wasmExports["V"];Module["_EVP_PKEY_CTX_new_from_name"]=wasmExports["W"];Module["_EVP_PKEY_CTX_new_from_pkey"]=wasmExports["X"];Module["_EVP_PKEY_CTX_free"]=wasmExports["Y"];Module["_EVP_PKEY_CTX_set_params"]=wasmExports["Z"];Module["_CRYPTO_memcmp"]=wasmExports["_"];Module["_OpenSSL_version_num"]=wasmExports["$"];Module["_OPENSSL_cleanse"]=wasmExports["aa"];Module["_OSSL_PARAM_construct_int"]=wasmExports["ba"];Module["_OSSL_PARAM_construct_BN"]=wasmExports["ca"];Module["_OSSL_PARAM_construct_utf8_string"]=wasmExports["da"];Module["_OSSL_PARAM_construct_octet_string"]=wasmExports["ea"];Module["_OSSL_PARAM_construct_end"]=wasmExports["fa"];__emscripten_timeout=wasmExports["ga"];Module["_free"]=wasmExports["ha"];Module["_malloc"]=wasmExports["ia"];wasmMemory=wasmExports["s"];wasmExports["__indirect_function_table"]}var wasmImports={m:()=>{},c:()=>0,e:()=>0,d:()=>0,f:()=>0,n:function(dirfd,path,flags,varargs){SYSCALLS.varargs=varargs},l:()=>{},q:()=>abort(""),i:()=>{0},j:(which,timeout_ms)=>{if(timers.has(which)){clearTimeout(timers.get(which));timers.delete(which)}if(!timeout_ms)return 0;var id=setTimeout(()=>{timers.delete(which);callUserCallback(__emscripten_timeout,which,_emscripten_get_now())},timeout_ms);timers.set(which,id);return 0},g:function(clk_id,ignored_precision,ptime){ignored_precision=bigintToI53Checked(ignored_precision);if(!checkWasiClock(clk_id))return 28;var now;if(clk_id===0)now=_emscripten_date_now();else if(1)now=_emscripten_get_now();else return 52;var nsec=Math.round(now*1e6);HEAP64[ptime>>3]=BigInt(nsec);return 0},a:_emscripten_date_now,r:requestedSize=>{var oldSize=HEAPU8.length;requestedSize>>>=0;var maxHeapSize=getHeapMax();if(requestedSize>maxHeapSize)return false;for(var cutDown=1;cutDown<=4;cutDown*=2){var overGrownHeapSize=oldSize*(1+.2/cutDown);overGrownHeapSize=Math.min(overGrownHeapSize,requestedSize+100663296);var newSize=Math.min(maxHeapSize,alignMemory(Math.max(requestedSize,overGrownHeapSize),65536));var replacement=growMemory(newSize);if(replacement)return true}return false},o:(__environ,environ_buf)=>{var bufSize=0;var envp=0;for(var string of getEnvStrings()){var ptr=environ_buf+bufSize;HEAPU32[__environ+envp>>2]=ptr;bufSize+=stringToUTF8(string,ptr,1/0)+1;envp+=4}return 0},p:(penviron_count,penviron_buf_size)=>{var strings=getEnvStrings();HEAPU32[penviron_count>>2]=strings.length;var bufSize=0;for(var string of strings)bufSize+=lengthBytesUTF8(string)+1;HEAPU32[penviron_buf_size>>2]=bufSize;return 0},b:()=>52,h:_proc_exit,k:(buffer,size)=>randomFill(HEAPU8.subarray(buffer,buffer+size))};var wasmExports;wasmExports=await async function(){var info=getWasmImports();wasmBinaryFile??=findWasmBinary();var result=await instantiateAsync(wasmBinary,wasmBinaryFile,info);result.module;return function(instance){wasmExports=instance.exports;assignWasmExports(wasmExports);updateMemoryViews();return wasmExports}(result.instance)}();await async function(){preRun();if(ABORT)return;initRuntime();postRun()}();
;return Module}export default createCrypto;

globalThis.createCrypto = createCrypto;
(function dartProgram(){function copyProperties(a,b){var s=Object.keys(a)
for(var r=0;r<s.length;r++){var q=s[r]
b[q]=a[q]}}function mixinPropertiesHard(a,b){var s=Object.keys(a)
for(var r=0;r<s.length;r++){var q=s[r]
if(!b.hasOwnProperty(q)){b[q]=a[q]}}}function mixinPropertiesEasy(a,b){Object.assign(b,a)}var z=function(){var s=function(){}
s.prototype={p:{}}
var r=new s()
if(!(Object.getPrototypeOf(r)&&Object.getPrototypeOf(r).p===s.prototype.p))return false
try{if(typeof navigator!="undefined"&&typeof navigator.userAgent=="string"&&navigator.userAgent.indexOf("Chrome/")>=0)return true
if(typeof version=="function"&&version.length==0){var q=version()
if(/^\d+\.\d+\.\d+\.\d+$/.test(q))return true}}catch(p){}return false}()
function inherit(a,b){a.prototype.constructor=a
a.prototype["$i"+a.name]=a
if(b!=null){if(z){Object.setPrototypeOf(a.prototype,b.prototype)
return}var s=Object.create(b.prototype)
copyProperties(a.prototype,s)
a.prototype=s}}function inheritMany(a,b){for(var s=0;s<b.length;s++){inherit(b[s],a)}}function mixinEasy(a,b){mixinPropertiesEasy(b.prototype,a.prototype)
a.prototype.constructor=a}function mixinHard(a,b){mixinPropertiesHard(b.prototype,a.prototype)
a.prototype.constructor=a}function lazy(a,b,c,d){var s=a
a[b]=s
a[c]=function(){if(a[b]===s){a[b]=d()}a[c]=function(){return this[b]}
return a[b]}}function lazyFinal(a,b,c,d){var s=a
a[b]=s
a[c]=function(){if(a[b]===s){var r=d()
if(a[b]!==s){A.im(b)}a[b]=r}var q=a[b]
a[c]=function(){return q}
return q}}function makeConstList(a,b){if(b!=null)A.R(a,b)
a.$flags=7
return a}function convertToFastObject(a){function t(){}t.prototype=a
new t()
return a}function convertAllToFastObject(a){for(var s=0;s<a.length;++s){convertToFastObject(a[s])}}var y=0
function instanceTearOffGetter(a,b){var s=null
return a?function(c){if(s===null)s=A.dZ(b)
return new s(c,this)}:function(){if(s===null)s=A.dZ(b)
return new s(this,null)}}function staticTearOffGetter(a){var s=null
return function(){if(s===null)s=A.dZ(a).prototype
return s}}var x=0
function tearOffParameters(a,b,c,d,e,f,g,h,i,j){if(typeof h=="number"){h+=x}return{co:a,iS:b,iI:c,rC:d,dV:e,cs:f,fs:g,fT:h,aI:i||0,nDA:j}}function installStaticTearOff(a,b,c,d,e,f,g,h){var s=tearOffParameters(a,true,false,c,d,e,f,g,h,false)
var r=staticTearOffGetter(s)
a[b]=r}function installInstanceTearOff(a,b,c,d,e,f,g,h,i,j){c=!!c
var s=tearOffParameters(a,false,c,d,e,f,g,h,i,!!j)
var r=instanceTearOffGetter(c,s)
a[b]=r}function setOrUpdateInterceptorsByTag(a){var s=v.interceptorsByTag
if(!s){v.interceptorsByTag=a
return}copyProperties(a,s)}function setOrUpdateLeafTags(a){var s=v.leafTags
if(!s){v.leafTags=a
return}copyProperties(a,s)}function updateTypes(a){var s=v.types
var r=s.length
s.push.apply(s,a)
return r}function updateHolder(a,b){copyProperties(b,a)
return a}var hunkHelpers=function(){var s=function(a,b,c,d,e){return function(f,g,h,i){return installInstanceTearOff(f,g,a,b,c,d,[h],i,e,false)}},r=function(a,b,c,d){return function(e,f,g,h){return installStaticTearOff(e,f,a,b,c,[g],h,d)}}
return{inherit:inherit,inheritMany:inheritMany,mixin:mixinEasy,mixinHard:mixinHard,installStaticTearOff:installStaticTearOff,installInstanceTearOff:installInstanceTearOff,_instance_0u:s(0,0,null,["$0"],0),_instance_1u:s(0,1,null,["$1"],0),_instance_2u:s(0,2,null,["$2"],0),_instance_0i:s(1,0,null,["$0"],0),_instance_1i:s(1,1,null,["$1"],0),_instance_2i:s(1,2,null,["$2"],0),_static_0:r(0,null,["$0"],0),_static_1:r(1,null,["$1"],0),_static_2:r(2,null,["$2"],0),makeConstList:makeConstList,lazy:lazy,lazyFinal:lazyFinal,updateHolder:updateHolder,convertToFastObject:convertToFastObject,updateTypes:updateTypes,setOrUpdateInterceptorsByTag:setOrUpdateInterceptorsByTag,setOrUpdateLeafTags:setOrUpdateLeafTags}}()
function initializeDeferredHunk(a){x=v.types.length
a(hunkHelpers,v,w,$)}var J={
e4(a,b,c,d){return{i:a,p:b,e:c,x:d}},
dp(a){var s,r,q,p,o,n="_$dart_js",m=a[v.dispatchPropertyName]
if(m==null)if($.e2==null){A.ia()
m=a[v.dispatchPropertyName]}if(m!=null){s=m.p
if(!1===s)return m.i
if(!0===s)return a
r=Object.getPrototypeOf(a)
if(s===r)return m.i
if(m.e===r)throw A.b(A.eu("Return interceptor for "+A.l(s(a,m))))}q=a.constructor
if(q==null)p=null
else{o=$.d4
if(o==null)o=$.d4=A.dn(n)
p=q[o]}if(p!=null)return p
p=A.ig(a)
if(p!=null)return p
if(typeof a=="function")return B.H
s=Object.getPrototypeOf(a)
if(s==null)return B.t
if(s===Object.prototype)return B.t
if(typeof q=="function"){o=$.d4
if(o==null)o=$.d4=A.dn(n)
Object.defineProperty(q,o,{value:B.l,enumerable:false,writable:true,configurable:true})
return B.l}return B.l},
an(a){if(typeof a=="number"){if(Math.floor(a)==a)return J.aP.prototype
return J.bG.prototype}if(typeof a=="string")return J.at.prototype
if(a==null)return J.aQ.prototype
if(typeof a=="boolean")return J.bF.prototype
if(Array.isArray(a))return J.q.prototype
if(typeof a!="object"){if(typeof a=="function")return J.T.prototype
if(typeof a=="symbol")return J.av.prototype
if(typeof a=="bigint")return J.au.prototype
return a}if(a instanceof A.j)return a
return J.dp(a)},
dm(a){if(typeof a=="string")return J.at.prototype
if(a==null)return a
if(Array.isArray(a))return J.q.prototype
if(typeof a!="object"){if(typeof a=="function")return J.T.prototype
if(typeof a=="symbol")return J.av.prototype
if(typeof a=="bigint")return J.au.prototype
return a}if(a instanceof A.j)return a
return J.dp(a)},
eX(a){if(a==null)return a
if(Array.isArray(a))return J.q.prototype
if(typeof a!="object"){if(typeof a=="function")return J.T.prototype
if(typeof a=="symbol")return J.av.prototype
if(typeof a=="bigint")return J.au.prototype
return a}if(a instanceof A.j)return a
return J.dp(a)},
e1(a){if(a==null)return a
if(typeof a!="object"){if(typeof a=="function")return J.T.prototype
if(typeof a=="symbol")return J.av.prototype
if(typeof a=="bigint")return J.au.prototype
return a}if(a instanceof A.j)return a
return J.dp(a)},
aK(a,b){if(a==null)return b==null
if(typeof a!="object")return b!=null&&a===b
return J.an(a).H(a,b)},
fh(a,b){if(typeof b==="number")if(Array.isArray(a)||A.id(a,a[v.dispatchPropertyName]))if(b>>>0===b&&b<a.length)return a[b]
return J.eX(a).q(a,b)},
fi(a,b,c){return J.e1(a).aG(a,b,c)},
fj(a,b,c){return J.e1(a).aH(a,b,c)},
A(a){return J.an(a).gn(a)},
fk(a){return J.eX(a).gE(a)},
af(a){return J.dm(a).gj(a)},
fl(a){return J.an(a).gk(a)},
fm(a,b,c){return J.e1(a).F(a,b,c)},
br(a){return J.an(a).i(a)},
bD:function bD(){},
bF:function bF(){},
aQ:function aQ(){},
aR:function aR(){},
a0:function a0(){},
bT:function bT(){},
b3:function b3(){},
T:function T(){},
au:function au(){},
av:function av(){},
q:function q(a){this.$ti=a},
bE:function bE(){},
cq:function cq(a){this.$ti=a},
bs:function bs(a,b,c){var _=this
_.a=a
_.b=b
_.c=0
_.d=null
_.$ti=c},
bH:function bH(){},
aP:function aP(){},
bG:function bG(){},
at:function at(){}},A={dB:function dB(){},
V(a,b){a=a+b&536870911
a=a+((a&524287)<<10)&536870911
return a^a>>>6},
cG(a){a=a+((a&67108863)<<3)&536870911
a^=a>>>11
return a+((a&16383)<<15)&536870911},
dY(a,b,c){return a},
e3(a){var s,r
for(s=$.F.length,r=0;r<s;++r)if(a===$.F[r])return!0
return!1},
fC(){return new A.aA("No element")},
aw:function aw(a){this.a=a},
bx:function bx(a){this.a=a},
cF:function cF(){},
aN:function aN(){},
K:function K(){},
a1:function a1(a,b,c){var _=this
_.a=a
_.b=b
_.c=0
_.d=null
_.$ti=c},
aU:function aU(a,b,c){this.a=a
this.b=b
this.$ti=c},
y:function y(){},
a7:function a7(){},
aB:function aB(){},
b_:function b_(a,b){this.a=a
this.$ti=b},
f4(a){var s=A.f3(a)
if(s!=null)return s
return"minified:"+a},
id(a,b){var s
if(b!=null){s=b.x
if(s!=null)return s}return t.D.b(a)},
l(a){var s
if(typeof a=="string")return a
if(typeof a=="number"){if(a!==0)return""+a}else if(!0===a)return"true"
else if(!1===a)return"false"
else if(a==null)return"null"
s=J.br(a)
return s},
bU(a){var s,r=$.en
if(r==null)r=$.en=Symbol("identityHashCode")
s=a[r]
if(s==null){s=Math.random()*0x3fffffff|0
a[r]=s}return s},
bV(a){var s,r,q,p
if(a instanceof A.j)return A.E(A.Z(a),null)
s=J.an(a)
if(s===B.G||s===B.I||t.B.b(a)){r=B.n(a)
if(r!=="Object"&&r!=="")return r
q=a.constructor
if(typeof q=="function"){p=q.name
if(typeof p=="string"&&p!=="Object"&&p!=="")return p}}return A.E(A.Z(a),null)},
eo(a){var s,r,q
if(a==null||typeof a=="number"||A.dS(a))return J.br(a)
if(typeof a=="string")return JSON.stringify(a)
if(a instanceof A.a_)return a.i(0)
if(a instanceof A.a9)return a.aE(!0)
s=$.fg()
for(r=0;r<1;++r){q=s[r].bp(a)
if(q!=null)return q}return"Instance of '"+A.bV(a)+"'"},
fN(a){var s=a.$thrownJsError
if(s==null)return null
return A.aI(s)},
ep(a,b){var s
if(a.$thrownJsError==null){s=new Error()
A.t(a,s)
a.$thrownJsError=s
s.stack=b.i(0)}},
i8(a){throw A.b(A.hX(a))},
n(a,b){if(a==null)J.af(a)
throw A.b(A.e0(a,b))},
e0(a,b){var s,r="index"
if(!A.eO(b))return new A.I(!0,b,r,null)
s=J.af(a)
if(b<0||b>=s)return A.eh(b,s,a,r)
return new A.aZ(null,null,!0,b,r,"Value not in range")},
hX(a){return new A.I(!0,a,null,null)},
b(a){return A.t(a,new Error())},
t(a,b){var s
if(a==null)a=new A.W()
b.dartException=a
s=A.io
if("defineProperty" in Object){Object.defineProperty(b,"message",{get:s})
b.name=""}else b.toString=s
return b},
io(){return J.br(this.dartException)},
P(a,b){throw A.t(a,b==null?new Error():b)},
ad(a,b,c){var s
if(b==null)b=0
if(c==null)c=0
s=Error()
A.P(A.hl(a,b,c),s)},
hl(a,b,c){var s,r,q,p,o,n,m,l,k
if(typeof b=="string")s=b
else{r="[]=;add;removeWhere;retainWhere;removeRange;setRange;setInt8;setInt16;setInt32;setUint8;setUint16;setUint32;setFloat32;setFloat64".split(";")
q=r.length
p=b
if(p>q){c=p/q|0
p%=q}s=r[p]}o=typeof c=="string"?c:"modify;remove from;add to".split(";")[c]
n=t.j.b(a)?"list":"ByteData"
m=a.$flags|0
l="a "
if((m&4)!==0)k="constant "
else if((m&2)!==0){k="unmodifiable "
l="an "}else k=(m&1)!==0?"fixed-length ":""
return new A.a8("'"+s+"': Cannot "+o+" "+l+k+n)},
e5(a){throw A.b(A.bz(a))},
X(a){var s,r,q,p,o,n
a=A.ik(a.replace(String({}),"$receiver$"))
s=a.match(/\\\$[a-zA-Z]+\\\$/g)
if(s==null)s=A.R([],t.U)
r=s.indexOf("\\$arguments\\$")
q=s.indexOf("\\$argumentsExpr\\$")
p=s.indexOf("\\$expr\\$")
o=s.indexOf("\\$method\\$")
n=s.indexOf("\\$receiver\\$")
return new A.cH(a.replace(new RegExp("\\\\\\$arguments\\\\\\$","g"),"((?:x|[^x])*)").replace(new RegExp("\\\\\\$argumentsExpr\\\\\\$","g"),"((?:x|[^x])*)").replace(new RegExp("\\\\\\$expr\\\\\\$","g"),"((?:x|[^x])*)").replace(new RegExp("\\\\\\$method\\\\\\$","g"),"((?:x|[^x])*)").replace(new RegExp("\\\\\\$receiver\\\\\\$","g"),"((?:x|[^x])*)"),r,q,p,o,n)},
cI(a){return function($expr$){var $argumentsExpr$="$arguments$"
try{$expr$.$method$($argumentsExpr$)}catch(s){return s.message}}(a)},
et(a){return function($expr$){try{$expr$.$method$}catch(s){return s.message}}(a)},
dC(a,b){var s=b==null,r=s?null:b.method
return new A.bI(a,r,s?null:b.receiver)},
aq(a){var s
if(a==null)return new A.cu(a)
if(a instanceof A.aO){s=a.a
return A.ac(a,s==null?A.ce(s):s)}if(typeof a!=="object")return a
if("dartException" in a)return A.ac(a,a.dartException)
return A.hV(a)},
ac(a,b){if(t.C.b(b))if(b.$thrownJsError==null)b.$thrownJsError=a
return b},
hV(a){var s,r,q,p,o,n,m,l,k,j,i,h,g
if(!("message" in a))return a
s=a.message
if("number" in a&&typeof a.number=="number"){r=a.number
q=r&65535
if((B.c.aC(r,16)&8191)===10)switch(q){case 438:return A.ac(a,A.dC(A.l(s)+" (Error "+q+")",null))
case 445:case 5007:A.l(s)
return A.ac(a,new A.aY())}}if(a instanceof TypeError){p=$.f6()
o=$.f7()
n=$.f8()
m=$.f9()
l=$.fc()
k=$.fd()
j=$.fb()
$.fa()
i=$.ff()
h=$.fe()
g=p.D(s)
if(g!=null)return A.ac(a,A.dC(A.aE(s),g))
else{g=o.D(s)
if(g!=null){g.method="call"
return A.ac(a,A.dC(A.aE(s),g))}else if(n.D(s)!=null||m.D(s)!=null||l.D(s)!=null||k.D(s)!=null||j.D(s)!=null||m.D(s)!=null||i.D(s)!=null||h.D(s)!=null){A.aE(s)
return A.ac(a,new A.aY())}}return A.ac(a,new A.c0(typeof s=="string"?s:""))}if(a instanceof RangeError){if(typeof s=="string"&&s.indexOf("call stack")!==-1)return new A.b2()
s=function(b){try{return String(b)}catch(f){}return null}(a)
return A.ac(a,new A.I(!1,null,null,typeof s=="string"?s.replace(/^RangeError:\s*/,""):s))}if(typeof InternalError=="function"&&a instanceof InternalError)if(typeof s=="string"&&s==="too much recursion")return new A.b2()
return a},
aI(a){var s
if(a instanceof A.aO)return a.b
if(a==null)return new A.bd(a)
s=a.$cachedTrace
if(s!=null)return s
s=new A.bd(a)
if(typeof a==="object")a.$cachedTrace=s
return s},
f_(a){if(a==null)return J.A(a)
if(typeof a=="object")return A.bU(a)
return J.A(a)},
hw(a,b,c,d,e,f){t.Z.a(a)
switch(A.d(b)){case 0:return a.$0()
case 1:return a.$1(c)
case 2:return a.$2(c,d)
case 3:return a.$3(c,d,e)
case 4:return a.$4(c,d,e,f)}throw A.b(new A.cU("Unsupported number of arguments for wrapped closure"))},
bo(a,b){var s=a.$identity
if(!!s)return s
s=A.i1(a,b)
a.$identity=s
return s},
i1(a,b){var s
switch(b){case 0:s=a.$0
break
case 1:s=a.$1
break
case 2:s=a.$2
break
case 3:s=a.$3
break
case 4:s=a.$4
break
default:s=null}if(s!=null)return s.bind(a)
return function(c,d,e){return function(f,g,h,i){return e(c,d,f,g,h,i)}}(a,b,A.hw)},
ft(a2){var s,r,q,p,o,n,m,l,k,j,i=a2.co,h=a2.iS,g=a2.iI,f=a2.nDA,e=a2.aI,d=a2.fs,c=a2.cs,b=d[0],a=c[0],a0=i[b],a1=a2.fT
a1.toString
s=h?Object.create(new A.bX().constructor.prototype):Object.create(new A.ar(null,null).constructor.prototype)
s.$initialize=s.constructor
r=h?function static_tear_off(){this.$initialize()}:function tear_off(a3,a4){this.$initialize(a3,a4)}
s.constructor=r
r.prototype=s
s.$_name=b
s.$_target=a0
q=!h
if(q)p=A.ed(b,a0,g,f)
else{s.$static_name=b
p=a0}s.$S=A.fp(a1,h,g)
s[a]=p
for(o=p,n=1;n<d.length;++n){m=d[n]
if(typeof m=="string"){l=i[m]
k=m
m=l}else k=""
j=c[n]
if(j!=null){if(q)m=A.ed(k,m,g,f)
s[j]=m}if(n===e)o=m}s.$C=o
s.$R=a2.rC
s.$D=a2.dV
return r},
fp(a,b,c){if(typeof a=="number")return a
if(typeof a=="string"){if(b)throw A.b("Cannot compute signature for static tearoff.")
return function(d,e){return function(){return e(this,d)}}(a,A.fn)}throw A.b("Error in functionType of tearoff")},
fq(a,b,c,d){var s=A.ec
switch(b?-1:a){case 0:return function(e,f){return function(){return f(this)[e]()}}(c,s)
case 1:return function(e,f){return function(g){return f(this)[e](g)}}(c,s)
case 2:return function(e,f){return function(g,h){return f(this)[e](g,h)}}(c,s)
case 3:return function(e,f){return function(g,h,i){return f(this)[e](g,h,i)}}(c,s)
case 4:return function(e,f){return function(g,h,i,j){return f(this)[e](g,h,i,j)}}(c,s)
case 5:return function(e,f){return function(g,h,i,j,k){return f(this)[e](g,h,i,j,k)}}(c,s)
default:return function(e,f){return function(){return e.apply(f(this),arguments)}}(d,s)}},
ed(a,b,c,d){if(c)return A.fs(a,b,d)
return A.fq(b.length,d,a,b)},
fr(a,b,c,d){var s=A.ec,r=A.fo
switch(b?-1:a){case 0:throw A.b(new A.bW("Intercepted function with no arguments."))
case 1:return function(e,f,g){return function(){return f(this)[e](g(this))}}(c,r,s)
case 2:return function(e,f,g){return function(h){return f(this)[e](g(this),h)}}(c,r,s)
case 3:return function(e,f,g){return function(h,i){return f(this)[e](g(this),h,i)}}(c,r,s)
case 4:return function(e,f,g){return function(h,i,j){return f(this)[e](g(this),h,i,j)}}(c,r,s)
case 5:return function(e,f,g){return function(h,i,j,k){return f(this)[e](g(this),h,i,j,k)}}(c,r,s)
case 6:return function(e,f,g){return function(h,i,j,k,l){return f(this)[e](g(this),h,i,j,k,l)}}(c,r,s)
default:return function(e,f,g){return function(){var q=[g(this)]
Array.prototype.push.apply(q,arguments)
return e.apply(f(this),q)}}(d,r,s)}},
fs(a,b,c){var s,r
if($.ea==null)$.ea=A.e9("interceptor")
if($.eb==null)$.eb=A.e9("receiver")
s=b.length
r=A.fr(s,c,a,b)
return r},
dZ(a){return A.ft(a)},
fn(a,b){return A.bi(v.typeUniverse,A.Z(a.a),b)},
ec(a){return a.a},
fo(a){return a.b},
e9(a){var s,r,q,p=new A.ar("receiver","interceptor"),o=Object.getOwnPropertyNames(p)
o.$flags=1
s=o
for(o=s.length,r=0;r<o;++r){q=s[r]
if(p[q]===a)return q}throw A.b(A.x("Field name "+a+" not found.",null))},
dn(a){return v.getIsolateTag(a)},
il(){return v.G},
iK(a,b,c){Object.defineProperty(a,b,{value:c,enumerable:false,writable:true,configurable:true})},
ig(a){var s,r,q,p,o,n=A.aE($.eY.$1(a)),m=$.dl[n]
if(m!=null){Object.defineProperty(a,v.dispatchPropertyName,{value:m,enumerable:false,writable:true,configurable:true})
return m.i}s=$.du[n]
if(s!=null)return s
r=v.interceptorsByTag[n]
if(r==null){q=A.eJ($.eT.$2(a,n))
if(q!=null){m=$.dl[q]
if(m!=null){Object.defineProperty(a,v.dispatchPropertyName,{value:m,enumerable:false,writable:true,configurable:true})
return m.i}s=$.du[q]
if(s!=null)return s
r=v.interceptorsByTag[q]
n=q}}if(r==null)return null
s=r.prototype
p=n[0]
if(p==="!"){m=A.dw(s)
$.dl[n]=m
Object.defineProperty(a,v.dispatchPropertyName,{value:m,enumerable:false,writable:true,configurable:true})
return m.i}if(p==="~"){$.du[n]=s
return s}if(p==="-"){o=A.dw(s)
Object.defineProperty(Object.getPrototypeOf(a),v.dispatchPropertyName,{value:o,enumerable:false,writable:true,configurable:true})
return o.i}if(p==="+")return A.f1(a,s)
if(p==="*")throw A.b(A.eu(n))
if(v.leafTags[n]===true){o=A.dw(s)
Object.defineProperty(Object.getPrototypeOf(a),v.dispatchPropertyName,{value:o,enumerable:false,writable:true,configurable:true})
return o.i}else return A.f1(a,s)},
f1(a,b){var s=Object.getPrototypeOf(a)
Object.defineProperty(s,v.dispatchPropertyName,{value:J.e4(b,s,null,null),enumerable:false,writable:true,configurable:true})
return b},
dw(a){return J.e4(a,!1,null,!!a.$iB)},
ii(a,b,c){var s=b.prototype
if(v.leafTags[a]===true)return A.dw(s)
else return J.e4(s,c,null,null)},
ia(){if(!0===$.e2)return
$.e2=!0
A.ib()},
ib(){var s,r,q,p,o,n,m,l
$.dl=Object.create(null)
$.du=Object.create(null)
A.i9()
s=v.interceptorsByTag
r=Object.getOwnPropertyNames(s)
if(typeof window!="undefined"){window
q=function(){}
for(p=0;p<r.length;++p){o=r[p]
n=$.f2.$1(o)
if(n!=null){m=A.ii(o,s[o],n)
if(m!=null){Object.defineProperty(n,v.dispatchPropertyName,{value:m,enumerable:false,writable:true,configurable:true})
q.prototype=n}}}}for(p=0;p<r.length;++p){o=r[p]
if(/^[A-Za-z_]/.test(o)){l=s[o]
s["!"+o]=l
s["~"+o]=l
s["-"+o]=l
s["+"+o]=l
s["*"+o]=l}}},
i9(){var s,r,q,p,o,n,m=B.x()
m=A.aH(B.y,A.aH(B.z,A.aH(B.o,A.aH(B.o,A.aH(B.A,A.aH(B.B,A.aH(B.C(B.n),m)))))))
if(typeof dartNativeDispatchHooksTransformer!="undefined"){s=dartNativeDispatchHooksTransformer
if(typeof s=="function")s=[s]
if(Array.isArray(s))for(r=0;r<s.length;++r){q=s[r]
if(typeof q=="function")m=q(m)||m}}p=m.getTag
o=m.getUnknownTag
n=m.prototypeForTag
$.eY=new A.dr(p)
$.eT=new A.ds(o)
$.f2=new A.dt(n)},
aH(a,b){return a(b)||b},
i3(a,b){var s=b.length,r=v.rttc[""+s+";"+a]
if(r==null)return null
if(s===0)return r
if(s===r.length)return r.apply(null,b)
return r(b)},
ik(a){if(/[[\]{}()*+?.\\^$|]/.test(a))return a.replace(/[[\]{}()*+?.\\^$|]/g,"\\$&")
return a},
ba:function ba(a,b){this.a=a
this.b=b},
bb:function bb(a,b){this.a=a
this.b=b},
c9:function c9(a,b,c){var _=this
_.a=a
_.b=b
_.c=0
_.d=null
_.$ti=c},
aL:function aL(){},
aM:function aM(a,b,c){this.a=a
this.b=b
this.$ti=c},
b0:function b0(){},
cH:function cH(a,b,c,d,e,f){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.e=e
_.f=f},
aY:function aY(){},
bI:function bI(a,b,c){this.a=a
this.b=b
this.c=c},
c0:function c0(a){this.a=a},
cu:function cu(a){this.a=a},
aO:function aO(a,b){this.a=a
this.b=b},
bd:function bd(a){this.a=a
this.b=null},
a_:function a_(){},
bv:function bv(){},
bw:function bw(){},
bZ:function bZ(){},
bX:function bX(){},
ar:function ar(a,b){this.a=a
this.b=b},
bW:function bW(a){this.a=a},
aS:function aS(a){var _=this
_.a=0
_.f=_.e=_.d=_.c=_.b=null
_.r=0
_.$ti=a},
cr:function cr(a,b){var _=this
_.a=a
_.b=b
_.d=_.c=null},
dr:function dr(a){this.a=a},
ds:function ds(a){this.a=a},
dt:function dt(a){this.a=a},
a9:function a9(){},
ak:function ak(){},
im(a){throw A.t(new A.aw("Field '"+a+"' has been assigned during initialization."),new Error())},
fX(){var s=new A.cS()
return s.b=s},
cS:function cS(){this.b=null},
df(a,b,c){},
bl(a){return a},
fH(a,b,c){A.df(a,b,c)
return c==null?new DataView(a,b):new DataView(a,b,c)},
ej(a,b,c){A.df(a,b,c)
return c==null?new Uint8Array(a,b):new Uint8Array(a,b,c)},
Y(a,b,c){if(a>>>0!==a||a>=c)throw A.b(A.e0(b,a))},
a2:function a2(){},
ax:function ax(){},
aW:function aW(){},
da:function da(a){this.a=a},
bJ:function bJ(){},
u:function u(){},
aV:function aV(){},
C:function C(){},
bK:function bK(){},
bL:function bL(){},
bM:function bM(){},
bN:function bN(){},
bO:function bO(){},
bP:function bP(){},
bQ:function bQ(){},
aX:function aX(){},
a3:function a3(){},
b6:function b6(){},
b7:function b7(){},
b8:function b8(){},
b9:function b9(){},
dG(a,b){var s=b.c
return s==null?b.c=A.bg(a,"ah",[b.x]):s},
er(a){var s=a.w
if(s===6||s===7)return A.er(a.x)
return s===11||s===12},
fO(a){return a.as},
bp(a){return A.d9(v.typeUniverse,a,!1)},
al(a1,a2,a3,a4){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c,b,a,a0=a2.w
switch(a0){case 5:case 1:case 2:case 3:case 4:return a2
case 6:s=a2.x
r=A.al(a1,s,a3,a4)
if(r===s)return a2
return A.eB(a1,r,!0)
case 7:s=a2.x
r=A.al(a1,s,a3,a4)
if(r===s)return a2
return A.eA(a1,r,!0)
case 8:q=a2.y
p=A.aG(a1,q,a3,a4)
if(p===q)return a2
return A.bg(a1,a2.x,p)
case 9:o=a2.x
n=A.al(a1,o,a3,a4)
m=a2.y
l=A.aG(a1,m,a3,a4)
if(n===o&&l===m)return a2
return A.dK(a1,n,l)
case 10:k=a2.x
j=a2.y
i=A.aG(a1,j,a3,a4)
if(i===j)return a2
return A.eC(a1,k,i)
case 11:h=a2.x
g=A.al(a1,h,a3,a4)
f=a2.y
e=A.hS(a1,f,a3,a4)
if(g===h&&e===f)return a2
return A.ez(a1,g,e)
case 12:d=a2.y
a4+=d.length
c=A.aG(a1,d,a3,a4)
o=a2.x
n=A.al(a1,o,a3,a4)
if(c===d&&n===o)return a2
return A.dL(a1,n,c,!0)
case 13:b=a2.x
if(b<a4)return a2
a=a3[b-a4]
if(a==null)return a2
return a
default:throw A.b(A.bu("Attempted to substitute unexpected RTI kind "+a0))}},
aG(a,b,c,d){var s,r,q,p,o=b.length,n=A.db(o)
for(s=!1,r=0;r<o;++r){q=b[r]
p=A.al(a,q,c,d)
if(p!==q)s=!0
n[r]=p}return s?n:b},
hT(a,b,c,d){var s,r,q,p,o,n,m=b.length,l=A.db(m)
for(s=!1,r=0;r<m;r+=3){q=b[r]
p=b[r+1]
o=b[r+2]
n=A.al(a,o,c,d)
if(n!==o)s=!0
l.splice(r,3,q,p,n)}return s?l:b},
hS(a,b,c,d){var s,r=b.a,q=A.aG(a,r,c,d),p=b.b,o=A.aG(a,p,c,d),n=b.c,m=A.hT(a,n,c,d)
if(q===r&&o===p&&m===n)return b
s=new A.c8()
s.a=q
s.b=o
s.c=m
return s},
R(a,b){a[v.arrayRti]=b
return a},
eW(a){var s=a.$S
if(s!=null){if(typeof s=="number")return A.i7(s)
return a.$S()}return null},
ic(a,b){var s
if(A.er(b))if(a instanceof A.a_){s=A.eW(a)
if(s!=null)return s}return A.Z(a)},
Z(a){if(a instanceof A.j)return A.ab(a)
if(Array.isArray(a))return A.bj(a)
return A.dR(J.an(a))},
bj(a){var s=a[v.arrayRti],r=t.b
if(s==null)return r
if(s.constructor!==r.constructor)return r
return s},
ab(a){var s=a.$ti
return s!=null?s:A.dR(a)},
dR(a){var s=a.constructor,r=s.$ccache
if(r!=null)return r
return A.ht(a,s)},
ht(a,b){var s=a instanceof A.a_?Object.getPrototypeOf(Object.getPrototypeOf(a)).constructor:b,r=A.hd(v.typeUniverse,s.name)
b.$ccache=r
return r},
i7(a){var s,r=v.types,q=r[a]
if(typeof q=="string"){s=A.d9(v.typeUniverse,q,!1)
r[a]=s
return s}return q},
i6(a){return A.am(A.ab(a))},
dV(a){var s
if(a instanceof A.a9)return A.i5(a.$r,a.aq())
s=a instanceof A.a_?A.eW(a):null
if(s!=null)return s
if(t.R.b(a))return J.fl(a).a
if(Array.isArray(a))return A.bj(a)
return A.Z(a)},
am(a){var s=a.r
return s==null?a.r=new A.d8(a):s},
i5(a,b){var s,r,q=b,p=q.length
if(p===0)return t.d
if(0>=p)return A.n(q,0)
s=A.bi(v.typeUniverse,A.dV(q[0]),"@<0>")
for(r=1;r<p;++r){if(!(r<q.length))return A.n(q,r)
s=A.eE(v.typeUniverse,s,A.dV(q[r]))}return A.bi(v.typeUniverse,s,a)},
Q(a){return A.am(A.d9(v.typeUniverse,a,!1))},
hs(a){var s=this
s.b=A.hQ(s)
return s.b(a)},
hQ(a){var s,r,q,p,o
if(a===t.K)return A.hC
if(A.ao(a))return A.hG
s=a.w
if(s===6)return A.hp
if(s===1)return A.eQ
if(s===7)return A.hx
r=A.hP(a)
if(r!=null)return r
if(s===8){q=a.x
if(a.y.every(A.ao)){a.f="$i"+q
if(q==="f")return A.hA
if(a===t.m)return A.hz
return A.hF}}else if(s===10){p=A.i3(a.x,a.y)
o=p==null?A.eQ:p
return o==null?A.ce(o):o}return A.hn},
hP(a){if(a.w===8){if(a===t.S)return A.eO
if(a===t.i||a===t.o)return A.hB
if(a===t.N)return A.hE
if(a===t.y)return A.dS}return null},
hr(a){var s=this,r=A.hm
if(A.ao(s))r=A.hi
else if(s===t.K)r=A.ce
else if(A.aJ(s)){r=A.ho
if(s===t.a3)r=A.dc
else if(s===t.aD)r=A.eJ
else if(s===t.cG)r=A.hf
else if(s===t.ae)r=A.eI
else if(s===t.I)r=A.hg
else if(s===t.aQ)r=A.dN}else if(s===t.S)r=A.d
else if(s===t.N)r=A.aE
else if(s===t.y)r=A.dM
else if(s===t.o)r=A.hh
else if(s===t.i)r=A.eH
else if(s===t.m)r=A.O
s.a=r
return s.a(a)},
hn(a){var s=this
if(a==null)return A.aJ(s)
return A.ie(v.typeUniverse,A.ic(a,s),s)},
hp(a){if(a==null)return!0
return this.x.b(a)},
hF(a){var s,r=this
if(a==null)return A.aJ(r)
s=r.f
if(a instanceof A.j)return!!a[s]
return!!J.an(a)[s]},
hA(a){var s,r=this
if(a==null)return A.aJ(r)
if(typeof a!="object")return!1
if(Array.isArray(a))return!0
s=r.f
if(a instanceof A.j)return!!a[s]
return!!J.an(a)[s]},
hz(a){var s=this
if(a==null)return!1
if(typeof a=="object"){if(a instanceof A.j)return!!a[s.f]
return!0}if(typeof a=="function")return!0
return!1},
eP(a){if(typeof a=="object"){if(a instanceof A.j)return t.m.b(a)
return!0}if(typeof a=="function")return!0
return!1},
hm(a){var s=this
if(a==null){if(A.aJ(s))return a}else if(s.b(a))return a
throw A.t(A.eK(a,s),new Error())},
ho(a){var s=this
if(a==null||s.b(a))return a
throw A.t(A.eK(a,s),new Error())},
eK(a,b){return new A.be("TypeError: "+A.ev(a,A.E(b,null)))},
ev(a,b){return A.cm(a)+": type '"+A.E(A.dV(a),null)+"' is not a subtype of type '"+b+"'"},
H(a,b){return new A.be("TypeError: "+A.ev(a,b))},
hx(a){var s=this
return s.x.b(a)||A.dG(v.typeUniverse,s).b(a)},
hC(a){return a!=null},
ce(a){if(a!=null)return a
throw A.t(A.H(a,"Object"),new Error())},
hG(a){return!0},
hi(a){return a},
eQ(a){return!1},
dS(a){return!0===a||!1===a},
dM(a){if(!0===a)return!0
if(!1===a)return!1
throw A.t(A.H(a,"bool"),new Error())},
hf(a){if(!0===a)return!0
if(!1===a)return!1
if(a==null)return a
throw A.t(A.H(a,"bool?"),new Error())},
eH(a){if(typeof a=="number")return a
throw A.t(A.H(a,"double"),new Error())},
hg(a){if(typeof a=="number")return a
if(a==null)return a
throw A.t(A.H(a,"double?"),new Error())},
eO(a){return typeof a=="number"&&Math.floor(a)===a},
d(a){if(typeof a=="number"&&Math.floor(a)===a)return a
throw A.t(A.H(a,"int"),new Error())},
dc(a){if(typeof a=="number"&&Math.floor(a)===a)return a
if(a==null)return a
throw A.t(A.H(a,"int?"),new Error())},
hB(a){return typeof a=="number"},
hh(a){if(typeof a=="number")return a
throw A.t(A.H(a,"num"),new Error())},
eI(a){if(typeof a=="number")return a
if(a==null)return a
throw A.t(A.H(a,"num?"),new Error())},
hE(a){return typeof a=="string"},
aE(a){if(typeof a=="string")return a
throw A.t(A.H(a,"String"),new Error())},
eJ(a){if(typeof a=="string")return a
if(a==null)return a
throw A.t(A.H(a,"String?"),new Error())},
O(a){if(A.eP(a))return a
throw A.t(A.H(a,"JSObject"),new Error())},
dN(a){if(a==null)return a
if(A.eP(a))return a
throw A.t(A.H(a,"JSObject?"),new Error())},
eR(a,b){var s,r,q
for(s="",r="",q=0;q<a.length;++q,r=", ")s+=r+A.E(a[q],b)
return s},
hJ(a,b){var s,r,q,p,o,n,m=a.x,l=a.y
if(""===m)return"("+A.eR(l,b)+")"
s=l.length
r=m.split(",")
q=r.length-s
for(p="(",o="",n=0;n<s;++n,o=", "){p+=o
if(q===0)p+="{"
p+=A.E(l[n],b)
if(q>=0)p+=" "+r[q];++q}return p+"})"},
eL(a3,a4,a5){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c,b,a,a0,a1=", ",a2=null
if(a5!=null){s=a5.length
if(a4==null)a4=A.R([],t.U)
else a2=a4.length
r=a4.length
for(q=s;q>0;--q)B.a.m(a4,"T"+(r+q))
for(p=t.X,o="<",n="",q=0;q<s;++q,n=a1){m=a4.length
l=m-1-q
if(!(l>=0))return A.n(a4,l)
o=o+n+a4[l]
k=a5[q]
j=k.w
if(!(j===2||j===3||j===4||j===5||k===p))o+=" extends "+A.E(k,a4)}o+=">"}else o=""
p=a3.x
i=a3.y
h=i.a
g=h.length
f=i.b
e=f.length
d=i.c
c=d.length
b=A.E(p,a4)
for(a="",a0="",q=0;q<g;++q,a0=a1)a+=a0+A.E(h[q],a4)
if(e>0){a+=a0+"["
for(a0="",q=0;q<e;++q,a0=a1)a+=a0+A.E(f[q],a4)
a+="]"}if(c>0){a+=a0+"{"
for(a0="",q=0;q<c;q+=3,a0=a1){a+=a0
if(d[q+1])a+="required "
a+=A.E(d[q+2],a4)+" "+d[q]}a+="}"}if(a2!=null){a4.toString
a4.length=a2}return o+"("+a+") => "+b},
E(a,b){var s,r,q,p,o,n,m,l=a.w
if(l===5)return"erased"
if(l===2)return"dynamic"
if(l===3)return"void"
if(l===1)return"Never"
if(l===4)return"any"
if(l===6){s=a.x
r=A.E(s,b)
q=s.w
return(q===11||q===12?"("+r+")":r)+"?"}if(l===7)return"FutureOr<"+A.E(a.x,b)+">"
if(l===8){p=A.hU(a.x)
o=a.y
return o.length>0?p+("<"+A.eR(o,b)+">"):p}if(l===10)return A.hJ(a,b)
if(l===11)return A.eL(a,b,null)
if(l===12)return A.eL(a.x,b,a.y)
if(l===13){n=a.x
m=b.length
n=m-1-n
if(!(n>=0&&n<m))return A.n(b,n)
return b[n]}return"?"},
hU(a){var s=A.f3(a)
if(s!=null)return s
return"minified:"+a},
he(a,b){var s=a.tR[b]
while(typeof s=="string")s=a.tR[s]
return s},
hd(a,b){var s,r,q,p,o,n=a.eT,m=n[b]
if(m==null)return A.d9(a,b,!1)
else if(typeof m=="number"){s=m
r=A.bh(a,5,"#")
q=A.db(s)
for(p=0;p<s;++p)q[p]=r
o=A.bg(a,b,q)
n[b]=o
return o}else return m},
hc(a,b){return A.eF(a.tR,b)},
hb(a,b){return A.eF(a.eT,b)},
d9(a,b,c){var s,r=a.eC,q=r.get(b)
if(q!=null)return q
s=A.eD(a,null,b,!1)
r.set(b,s)
return s},
bi(a,b,c){var s,r,q=b.z
if(q==null)q=b.z=new Map()
s=q.get(c)
if(s!=null)return s
r=A.eD(a,b,c,!0)
q.set(c,r)
return r},
eE(a,b,c){var s,r,q,p=b.Q
if(p==null)p=b.Q=new Map()
s=c.as
r=p.get(s)
if(r!=null)return r
q=A.dK(a,b,c.w===9?c.y:[c])
p.set(s,q)
return q},
eD(a,b,c,d){return A.h3(A.fY(a,b,c,d))},
aa(a,b){b.a=A.hr
b.b=A.hs
return b},
bh(a,b,c){var s,r,q=a.eC.get(c)
if(q!=null)return q
s=new A.L(null,null)
s.w=b
s.as=c
r=A.aa(a,s)
a.eC.set(c,r)
return r},
eB(a,b,c){var s,r=b.as+"?",q=a.eC.get(r)
if(q!=null)return q
s=A.h9(a,b,r,c)
a.eC.set(r,s)
return s},
h9(a,b,c,d){var s,r,q
if(d){s=b.w
r=!0
if(!A.ao(b))if(!(b===t.P||b===t.T))if(s!==6)r=s===7&&A.aJ(b.x)
if(r)return b
else if(s===1)return t.P}q=new A.L(null,null)
q.w=6
q.x=b
q.as=c
return A.aa(a,q)},
eA(a,b,c){var s,r=b.as+"/",q=a.eC.get(r)
if(q!=null)return q
s=A.h7(a,b,r,c)
a.eC.set(r,s)
return s},
h7(a,b,c,d){var s,r
if(d){s=b.w
if(A.ao(b)||b===t.K)return b
else if(s===1)return A.bg(a,"ah",[b])
else if(b===t.P||b===t.T)return t.bc}r=new A.L(null,null)
r.w=7
r.x=b
r.as=c
return A.aa(a,r)},
ha(a,b){var s,r,q=""+b+"^",p=a.eC.get(q)
if(p!=null)return p
s=new A.L(null,null)
s.w=13
s.x=b
s.as=q
r=A.aa(a,s)
a.eC.set(q,r)
return r},
bf(a){var s,r,q,p=a.length
for(s="",r="",q=0;q<p;++q,r=",")s+=r+a[q].as
return s},
h6(a){var s,r,q,p,o,n=a.length
for(s="",r="",q=0;q<n;q+=3,r=","){p=a[q]
o=a[q+1]?"!":":"
s+=r+p+o+a[q+2].as}return s},
bg(a,b,c){var s,r,q,p=b
if(c.length>0)p+="<"+A.bf(c)+">"
s=a.eC.get(p)
if(s!=null)return s
r=new A.L(null,null)
r.w=8
r.x=b
r.y=c
if(c.length>0)r.c=c[0]
r.as=p
q=A.aa(a,r)
a.eC.set(p,q)
return q},
dK(a,b,c){var s,r,q,p,o,n
if(b.w===9){s=b.x
r=b.y.concat(c)}else{r=c
s=b}q=s.as+(";<"+A.bf(r)+">")
p=a.eC.get(q)
if(p!=null)return p
o=new A.L(null,null)
o.w=9
o.x=s
o.y=r
o.as=q
n=A.aa(a,o)
a.eC.set(q,n)
return n},
eC(a,b,c){var s,r,q="+"+(b+"("+A.bf(c)+")"),p=a.eC.get(q)
if(p!=null)return p
s=new A.L(null,null)
s.w=10
s.x=b
s.y=c
s.as=q
r=A.aa(a,s)
a.eC.set(q,r)
return r},
ez(a,b,c){var s,r,q,p,o,n=b.as,m=c.a,l=m.length,k=c.b,j=k.length,i=c.c,h=i.length,g="("+A.bf(m)
if(j>0){s=l>0?",":""
g+=s+"["+A.bf(k)+"]"}if(h>0){s=l>0?",":""
g+=s+"{"+A.h6(i)+"}"}r=n+(g+")")
q=a.eC.get(r)
if(q!=null)return q
p=new A.L(null,null)
p.w=11
p.x=b
p.y=c
p.as=r
o=A.aa(a,p)
a.eC.set(r,o)
return o},
dL(a,b,c,d){var s,r=b.as+("<"+A.bf(c)+">"),q=a.eC.get(r)
if(q!=null)return q
s=A.h8(a,b,c,r,d)
a.eC.set(r,s)
return s},
h8(a,b,c,d,e){var s,r,q,p,o,n,m,l
if(e){s=c.length
r=A.db(s)
for(q=0,p=0;p<s;++p){o=c[p]
if(o.w===1){r[p]=o;++q}}if(q>0){n=A.al(a,b,r,0)
m=A.aG(a,c,r,0)
return A.dL(a,n,m,c!==m)}}l=new A.L(null,null)
l.w=12
l.x=b
l.y=c
l.as=d
return A.aa(a,l)},
fY(a,b,c,d){return{u:a,e:b,r:c,s:[],p:0,n:d}},
h3(a){var s,r,q,p,o,n,m,l=a.r,k=a.s
for(s=l.length,r=0;r<s;){q=l.charCodeAt(r)
if(q>=48&&q<=57)r=A.h_(r+1,q,l,k)
else if((((q|32)>>>0)-97&65535)<26||q===95||q===36||q===124)r=A.ex(a,r,l,k,!1)
else if(q===46)r=A.ex(a,r,l,k,!0)
else{++r
switch(q){case 44:break
case 58:k.push(!1)
break
case 33:k.push(!0)
break
case 59:k.push(A.aj(a.u,a.e,k.pop()))
break
case 94:k.push(A.ha(a.u,k.pop()))
break
case 35:k.push(A.bh(a.u,5,"#"))
break
case 64:k.push(A.bh(a.u,2,"@"))
break
case 126:k.push(A.bh(a.u,3,"~"))
break
case 60:k.push(a.p)
a.p=k.length
break
case 62:A.h1(a,k)
break
case 38:A.h0(a,k)
break
case 63:p=a.u
k.push(A.eB(p,A.aj(p,a.e,k.pop()),a.n))
break
case 47:p=a.u
k.push(A.eA(p,A.aj(p,a.e,k.pop()),a.n))
break
case 40:k.push(-3)
k.push(a.p)
a.p=k.length
break
case 41:A.fZ(a,k)
break
case 91:k.push(a.p)
a.p=k.length
break
case 93:o=k.splice(a.p)
A.ey(a.u,a.e,o)
a.p=k.pop()
k.push(o)
k.push(-1)
break
case 123:k.push(a.p)
a.p=k.length
break
case 125:o=k.splice(a.p)
A.h4(a.u,a.e,o)
a.p=k.pop()
k.push(o)
k.push(-2)
break
case 43:n=l.indexOf("(",r)
k.push(l.substring(r,n))
k.push(-4)
k.push(a.p)
a.p=k.length
r=n+1
break
default:throw"Bad character "+q}}}m=k.pop()
return A.aj(a.u,a.e,m)},
h_(a,b,c,d){var s,r,q=b-48
for(s=c.length;a<s;++a){r=c.charCodeAt(a)
if(!(r>=48&&r<=57))break
q=q*10+(r-48)}d.push(q)
return a},
ex(a,b,c,d,e){var s,r,q,p,o,n,m=b+1
for(s=c.length;m<s;++m){r=c.charCodeAt(m)
if(r===46){if(e)break
e=!0}else{if(!((((r|32)>>>0)-97&65535)<26||r===95||r===36||r===124))q=r>=48&&r<=57
else q=!0
if(!q)break}}p=c.substring(b,m)
if(e){s=a.u
o=a.e
if(o.w===9)o=o.x
n=A.he(s,o.x)[p]
if(n==null)A.P('No "'+p+'" in "'+A.fO(o)+'"')
d.push(A.bi(s,o,n))}else d.push(p)
return m},
h1(a,b){var s,r=a.u,q=A.ew(a,b),p=b.pop()
if(typeof p=="string")b.push(A.bg(r,p,q))
else{s=A.aj(r,a.e,p)
switch(s.w){case 11:b.push(A.dL(r,s,q,a.n))
break
default:b.push(A.dK(r,s,q))
break}}},
fZ(a,b){var s,r,q,p=a.u,o=b.pop(),n=null,m=null
if(typeof o=="number")switch(o){case-1:n=b.pop()
break
case-2:m=b.pop()
break
default:b.push(o)
break}else b.push(o)
s=A.ew(a,b)
o=b.pop()
switch(o){case-3:o=b.pop()
if(n==null)n=p.sEA
if(m==null)m=p.sEA
r=A.aj(p,a.e,o)
q=new A.c8()
q.a=s
q.b=n
q.c=m
b.push(A.ez(p,r,q))
return
case-4:b.push(A.eC(p,b.pop(),s))
return
default:throw A.b(A.bu("Unexpected state under `()`: "+A.l(o)))}},
h0(a,b){var s=b.pop()
if(0===s){b.push(A.bh(a.u,1,"0&"))
return}if(1===s){b.push(A.bh(a.u,4,"1&"))
return}throw A.b(A.bu("Unexpected extended operation "+A.l(s)))},
ew(a,b){var s=b.splice(a.p)
A.ey(a.u,a.e,s)
a.p=b.pop()
return s},
aj(a,b,c){if(typeof c=="string")return A.bg(a,c,a.sEA)
else if(typeof c=="number"){b.toString
return A.h2(a,b,c)}else return c},
ey(a,b,c){var s,r=c.length
for(s=0;s<r;++s)c[s]=A.aj(a,b,c[s])},
h4(a,b,c){var s,r=c.length
for(s=2;s<r;s+=3)c[s]=A.aj(a,b,c[s])},
h2(a,b,c){var s,r,q=b.w
if(q===9){if(c===0)return b.x
s=b.y
r=s.length
if(c<=r)return s[c-1]
c-=r
b=b.x
q=b.w}else if(c===0)return b
if(q!==8)throw A.b(A.bu("Indexed base must be an interface type"))
s=b.y
if(c<=s.length)return s[c-1]
throw A.b(A.bu("Bad index "+c+" for "+b.i(0)))},
ie(a,b,c){var s,r=b.d
if(r==null)r=b.d=new Map()
s=r.get(c)
if(s==null){s=A.p(a,b,null,c,null)
r.set(c,s)}return s},
p(a,b,c,d,e){var s,r,q,p,o,n,m,l,k,j,i
if(b===d)return!0
if(A.ao(d))return!0
s=b.w
if(s===4)return!0
if(A.ao(b))return!1
if(b.w===1)return!0
r=s===13
if(r)if(A.p(a,c[b.x],c,d,e))return!0
q=d.w
p=t.P
if(b===p||b===t.T){if(q===7)return A.p(a,b,c,d.x,e)
return d===p||d===t.T||q===6}if(d===t.K){if(s===7)return A.p(a,b.x,c,d,e)
return s!==6}if(s===7){if(!A.p(a,b.x,c,d,e))return!1
return A.p(a,A.dG(a,b),c,d,e)}if(s===6)return A.p(a,p,c,d,e)&&A.p(a,b.x,c,d,e)
if(q===7){if(A.p(a,b,c,d.x,e))return!0
return A.p(a,b,c,A.dG(a,d),e)}if(q===6)return A.p(a,b,c,p,e)||A.p(a,b,c,d.x,e)
if(r)return!1
p=s!==11
if((!p||s===12)&&d===t.Z)return!0
o=s===10
if(o&&d===t.J)return!0
if(q===12){if(b===t.g)return!0
if(s!==12)return!1
n=b.y
m=d.y
l=n.length
if(l!==m.length)return!1
c=c==null?n:n.concat(c)
e=e==null?m:m.concat(e)
for(k=0;k<l;++k){j=n[k]
i=m[k]
if(!A.p(a,j,c,i,e)||!A.p(a,i,e,j,c))return!1}return A.eN(a,b.x,c,d.x,e)}if(q===11){if(b===t.g)return!0
if(p)return!1
return A.eN(a,b,c,d,e)}if(s===8){if(q!==8)return!1
return A.hy(a,b,c,d,e)}if(o&&q===10)return A.hD(a,b,c,d,e)
return!1},
eN(a3,a4,a5,a6,a7){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c,b,a,a0,a1,a2
if(!A.p(a3,a4.x,a5,a6.x,a7))return!1
s=a4.y
r=a6.y
q=s.a
p=r.a
o=q.length
n=p.length
if(o>n)return!1
m=n-o
l=s.b
k=r.b
j=l.length
i=k.length
if(o+j<n+i)return!1
for(h=0;h<o;++h){g=q[h]
if(!A.p(a3,p[h],a7,g,a5))return!1}for(h=0;h<m;++h){g=l[h]
if(!A.p(a3,p[o+h],a7,g,a5))return!1}for(h=0;h<i;++h){g=l[m+h]
if(!A.p(a3,k[h],a7,g,a5))return!1}f=s.c
e=r.c
d=f.length
c=e.length
for(b=0,a=0;a<c;a+=3){a0=e[a]
for(;;){if(b>=d)return!1
a1=f[b]
b+=3
if(a0<a1)return!1
a2=f[b-2]
if(a1<a0){if(a2)return!1
continue}g=e[a+1]
if(a2&&!g)return!1
g=f[b-1]
if(!A.p(a3,e[a+2],a7,g,a5))return!1
break}}while(b<d){if(f[b+1])return!1
b+=3}return!0},
hy(a,b,c,d,e){var s,r,q,p,o,n=b.x,m=d.x
while(n!==m){s=a.tR[n]
if(s==null)return!1
if(typeof s=="string"){n=s
continue}r=s[m]
if(r==null)return!1
q=r.length
p=q>0?new Array(q):v.typeUniverse.sEA
for(o=0;o<q;++o)p[o]=A.bi(a,b,r[o])
return A.eG(a,p,null,c,d.y,e)}return A.eG(a,b.y,null,c,d.y,e)},
eG(a,b,c,d,e,f){var s,r=b.length
for(s=0;s<r;++s)if(!A.p(a,b[s],d,e[s],f))return!1
return!0},
hD(a,b,c,d,e){var s,r=b.y,q=d.y,p=r.length
if(p!==q.length)return!1
if(b.x!==d.x)return!1
for(s=0;s<p;++s)if(!A.p(a,r[s],c,q[s],e))return!1
return!0},
aJ(a){var s=a.w,r=!0
if(!(a===t.P||a===t.T))if(!A.ao(a))if(s!==6)r=s===7&&A.aJ(a.x)
return r},
ao(a){var s=a.w
return s===2||s===3||s===4||s===5||a===t.X},
eF(a,b){var s,r,q=Object.keys(b),p=q.length
for(s=0;s<p;++s){r=q[s]
a[r]=b[r]}},
db(a){return a>0?new Array(a):v.typeUniverse.sEA},
L:function L(a,b){var _=this
_.a=a
_.b=b
_.r=_.f=_.d=_.c=null
_.w=0
_.as=_.Q=_.z=_.y=_.x=null},
c8:function c8(){this.c=this.b=this.a=null},
d8:function d8(a){this.a=a},
c7:function c7(){},
be:function be(a){this.a=a},
fT(){var s,r,q
if(self.scheduleImmediate!=null)return A.hY()
if(self.MutationObserver!=null&&self.document!=null){s={}
r=self.document.createElement("div")
q=self.document.createElement("span")
s.a=null
new self.MutationObserver(A.bo(new A.cP(s),1)).observe(r,{childList:true})
return new A.cO(s,r,q)}else if(self.setImmediate!=null)return A.hZ()
return A.i_()},
fU(a){self.scheduleImmediate(A.bo(new A.cQ(t.M.a(a)),0))},
fV(a){self.setImmediate(A.bo(new A.cR(t.M.a(a)),0))},
fW(a){t.M.a(a)
A.h5(0,a)},
h5(a,b){var s=new A.d6()
s.aO(a,b)
return s},
dU(a){return new A.c4(new A.r($.o,a.h("r<0>")),a.h("c4<0>"))},
dQ(a,b){a.$2(0,null)
b.b=!0
return b.a},
bk(a,b){A.hj(a,b)},
dP(a,b){b.a5(a)},
dO(a,b){b.a6(A.aq(a),A.aI(a))},
hj(a,b){var s,r,q=new A.dd(b),p=new A.de(b)
if(a instanceof A.r)a.aD(q,p,t.z)
else{s=t.z
if(a instanceof A.r)a.aM(q,p,s)
else{r=new A.r($.o,t._)
r.a=8
r.c=a
r.aD(q,p,s)}}},
dW(a){var s=function(b,c){return function(d,e){while(true){try{b(d,e)
break}catch(q){e=q
d=c}}}}(a,1),r=$.o
return r.aw(r,t.A.a(new A.dj(s)),t.H,t.S,t.z)},
ck(a){var s
if(t.C.b(a)){s=a.gK()
if(s!=null)return s}return B.i},
hu(a,b){var s=$.o
if(s===B.f)return null
s.aU(s,a,b)
return null},
hv(a,b){if($.o!==B.f)A.hu(a,b)
if(b==null)if(t.C.b(a)){b=a.gK()
if(b==null){A.ep(a,B.i)
b=B.i}}else b=B.i
else if(t.C.b(a))A.ep(a,b)
return new A.G(a,b)},
dI(a,b,c){var s,r,q,p,o,n={},m=n.a=a
for(s=t._;r=m.a,(r&4)!==0;m=a){a=s.a(m.c)
n.a=a}if(m===b){s=A.fP()
b.V(new A.G(new A.I(!0,m,null,"Cannot complete a future with itself"),s))
return}q=b.a&1
s=m.a=r|q
if((s&24)===0){p=t.F.a(b.c)
b.a=b.a&1|4
b.c=m
m.av(p)
return}if(!c)if(b.c==null)m=(s&16)===0||q!==0
else m=!1
else m=!0
if(m){p=b.P()
b.O(n.a)
A.aD(b,p)
return}b.a^=2
o=b.b
o.M(o,new A.cY(n,b))},
aD(a,b){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e={},d=e.a=a
for(s=t.n,r=t.F;;){q={}
p=d.a
o=(p&16)===0
n=!o
if(b==null){if(n&&(p&1)===0){m=s.a(d.c)
d=d.b
d.ar(d,m.a,m.b)}return}q.a=b
l=b.a
for(d=b;l!=null;d=l,l=k){d.a=null
A.aD(e.a,d)
q.a=l
k=l.a}j=e.a.c
q.b=n
q.c=j
if(o){p=d.c
p=(p&1)!==0||(p&15)===8}else p=!0
if(p){i=d.b.b
h=$.o
if(h!==i)$.o=i
else h=null
d=d.c
if((d&15)===8)new A.d1(q,e,n).$0()
else if(o){if((d&1)!==0)new A.d0(q,j).$0()}else if((d&2)!==0)new A.d_(e,q).$0()
if(h!=null)$.o=h
d=q.c
if(d instanceof A.r){p=q.a.$ti
p=p.h("ah<2>").b(d)||!p.y[1].b(d)}else p=!1
if(p){g=q.a.b
if((d.a&24)!==0){f=r.a(g.c)
g.c=null
b=g.R(f)
g.a=d.a&30|g.a&1
g.c=d.c
e.a=d
continue}else A.dI(d,g,!0)
return}}g=q.a.b
f=r.a(g.c)
g.c=null
b=g.R(f)
d=q.b
p=q.c
if(!d){g.$ti.c.a(p)
g.a=8
g.c=p}else{s.a(p)
g.a=g.a&1|16
g.c=p}e.a=g
d=g}},
hK(a,b){var s=t.Q
if(s.b(a))return b.aw(b,s.a(a),t.z,t.K,t.l)
s=t.v
if(s.b(a))return b.az(b,s.a(a),t.z,t.K)
throw A.b(A.e8(a,"onError",u.c))},
hI(){var s,r
for(s=$.aF;s!=null;s=$.aF){$.bn=null
r=s.b
$.aF=r
if(r==null)$.bm=null
s.a.$0()}},
hR(){$.dT=!0
try{A.hI()}finally{$.bn=null
$.dT=!1
if($.aF!=null)$.e7().$1(A.eU())}},
eS(a){var s=new A.c5(a),r=$.bm
if(r==null){$.aF=$.bm=s
if(!$.dT)$.e7().$1(A.eU())}else $.bm=r.b=s},
hO(a){var s,r,q,p=$.aF
if(p==null){A.eS(a)
$.bn=$.bm
return}s=new A.c5(a)
r=$.bn
if(r==null){s.b=p
$.aF=$.bn=s}else{q=r.b
s.b=q
$.bn=r.b=s
if(q==null)$.bm=s}},
iv(a,b){A.dY(a,"stream",t.K)
return new A.cc(b.h("cc<0>"))},
hM(a,b){A.hO(new A.di(a,b))},
hN(a,b){if(B.f!==a)b=a.b6(b,t.H)
A.eS(b)},
cP:function cP(a){this.a=a},
cO:function cO(a,b,c){this.a=a
this.b=b
this.c=c},
cQ:function cQ(a){this.a=a},
cR:function cR(a){this.a=a},
d6:function d6(){},
d7:function d7(a,b){this.a=a
this.b=b},
c4:function c4(a,b){this.a=a
this.b=!1
this.$ti=b},
dd:function dd(a){this.a=a},
de:function de(a){this.a=a},
dj:function dj(a){this.a=a},
G:function G(a,b){this.a=a
this.b=b},
c6:function c6(){},
b4:function b4(a,b){this.a=a
this.$ti=b},
ai:function ai(a,b,c,d,e){var _=this
_.a=null
_.b=a
_.c=b
_.d=c
_.e=d
_.$ti=e},
r:function r(a,b){var _=this
_.a=0
_.b=a
_.c=null
_.$ti=b},
cV:function cV(a,b){this.a=a
this.b=b},
cZ:function cZ(a,b){this.a=a
this.b=b},
cY:function cY(a,b){this.a=a
this.b=b},
cX:function cX(a,b){this.a=a
this.b=b},
cW:function cW(a,b){this.a=a
this.b=b},
d1:function d1(a,b,c){this.a=a
this.b=b
this.c=c},
d2:function d2(a,b){this.a=a
this.b=b},
d3:function d3(a){this.a=a},
d0:function d0(a,b){this.a=a
this.b=b},
d_:function d_(a,b){this.a=a
this.b=b},
c5:function c5(a){this.a=a
this.b=null},
cc:function cc(a){this.$ti=a},
cM:function cM(){},
cN:function cN(a,b,c){this.a=a
this.b=b
this.c=c},
di:function di(a,b){this.a=a
this.b=b},
fE(a,b){return new A.aS(a.h("@<0>").u(b).h("aS<1,2>"))},
fF(a){return new A.b5(a.h("b5<0>"))},
dJ(){var s=Object.create(null)
s["<non-identifier-key>"]=s
delete s["<non-identifier-key>"]
return s},
ei(a){var s,r
if(A.e3(a))return"{...}"
s=new A.bY("")
try{r={}
B.a.m($.F,a)
s.a+="{"
r.a=!0
a.bc(0,new A.cs(r,s))
s.a+="}"}finally{if(0>=$.F.length)return A.n($.F,-1)
$.F.pop()}r=s.a
return r.charCodeAt(0)==0?r:r},
b5:function b5(a){var _=this
_.a=0
_.f=_.e=_.d=_.c=_.b=null
_.r=0
_.$ti=a},
ca:function ca(a){this.a=a
this.b=null},
cb:function cb(a,b,c){var _=this
_.a=a
_.b=b
_.d=_.c=null
_.$ti=c},
e:function e(){},
aT:function aT(){},
cs:function cs(a,b){this.a=a
this.b=b},
a5:function a5(){},
bc:function bc(){},
fu(a,b){a=A.t(a,new Error())
if(a==null)a=A.ce(a)
a.stack=b.i(0)
throw a},
fG(a,b,c){var s,r,q=A.R([],c.h("q<0>"))
for(s=a.length,r=0;r<a.length;a.length===s||(0,A.e5)(a),++r)B.a.m(q,c.a(a[r]))
q.$flags=1
return q},
es(a,b,c){var s=J.fk(b)
if(!s.t())return a
if(c.length===0){do a+=A.l(s.gv())
while(s.t())}else{a+=A.l(s.gv())
while(s.t())a=a+c+A.l(s.gv())}return a},
fP(){return A.aI(new Error())},
cm(a){if(typeof a=="number"||A.dS(a)||a==null)return J.br(a)
if(typeof a=="string")return JSON.stringify(a)
return A.eo(a)},
fv(a,b){A.dY(a,"error",t.K)
A.dY(b,"stackTrace",t.l)
A.fu(a,b)},
bu(a){return new A.bt(a)},
x(a,b){return new A.I(!1,null,b,a)},
e8(a,b,c){return new A.I(!0,a,b,c)},
az(a,b,c,d,e){return new A.aZ(b,c,!0,a,d,"Invalid value")},
cD(a,b,c){if(0>a||a>c)throw A.b(A.az(a,0,c,"start",null))
if(b!=null){if(a>b||b>c)throw A.b(A.az(b,a,c,"end",null))
return b}return c},
eq(a,b){if(a<0)throw A.b(A.az(a,0,null,b,null))
return a},
eh(a,b,c,d){return new A.bC(b,!0,a,d,"Index out of range")},
aC(a){return new A.a8(a)},
eu(a){return new A.c_(a)},
M(a){return new A.aA(a)},
bz(a){return new A.by(a)},
fD(a,b,c){var s,r
if(A.e3(a)){if(b==="("&&c===")")return"(...)"
return b+"..."+c}s=A.R([],t.U)
B.a.m($.F,a)
try{A.hH(a,s)}finally{if(0>=$.F.length)return A.n($.F,-1)
$.F.pop()}r=A.es(b,t.W.a(s),", ")+c
return r.charCodeAt(0)==0?r:r},
dA(a,b,c){var s,r
if(A.e3(a))return b+"..."+c
s=new A.bY(b)
B.a.m($.F,a)
try{r=s
r.a=A.es(r.a,a,", ")}finally{if(0>=$.F.length)return A.n($.F,-1)
$.F.pop()}s.a+=c
r=s.a
return r.charCodeAt(0)==0?r:r},
hH(a,b){var s,r,q,p,o,n,m,l=a.gE(a),k=0,j=0
for(;;){if(!(k<80||j<3))break
if(!l.t())return
s=A.l(l.gv())
B.a.m(b,s)
k+=s.length+2;++j}if(!l.t()){if(j<=5)return
if(0>=b.length)return A.n(b,-1)
r=b.pop()
if(0>=b.length)return A.n(b,-1)
q=b.pop()}else{p=l.gv();++j
if(!l.t()){if(j<=4){B.a.m(b,A.l(p))
return}r=A.l(p)
if(0>=b.length)return A.n(b,-1)
q=b.pop()
k+=r.length+2}else{o=l.gv();++j
for(;l.t();p=o,o=n){n=l.gv();++j
if(j>100){for(;;){if(!(k>75&&j>3))break
if(0>=b.length)return A.n(b,-1)
k-=b.pop().length+2;--j}B.a.m(b,"...")
return}}q=A.l(p)
r=A.l(o)
k+=r.length+q.length+4}}if(j>b.length+2){k+=5
m="..."}else m=null
for(;;){if(!(k>80&&b.length>3))break
if(0>=b.length)return A.n(b,-1)
k-=b.pop().length+2
if(m==null){k+=5
m="..."}}if(m!=null)B.a.m(b,m)
B.a.m(b,q)
B.a.m(b,r)},
ek(a,b,c,d){var s
if(B.e===c){s=J.A(a)
b=J.A(b)
return A.cG(A.V(A.V($.cj(),s),b))}if(B.e===d){s=J.A(a)
b=J.A(b)
c=J.A(c)
return A.cG(A.V(A.V(A.V($.cj(),s),b),c))}s=J.A(a)
b=J.A(b)
c=J.A(c)
d=J.A(d)
d=A.cG(A.V(A.V(A.V(A.V($.cj(),s),b),c),d))
return d},
fI(a){var s,r,q=$.cj()
for(s=a.length,r=0;r<a.length;a.length===s||(0,A.e5)(a),++r)q=A.V(q,J.A(a[r]))
return A.cG(q)},
cT:function cT(){},
m:function m(){},
bt:function bt(a){this.a=a},
W:function W(){},
I:function I(a,b,c,d){var _=this
_.a=a
_.b=b
_.c=c
_.d=d},
aZ:function aZ(a,b,c,d,e,f){var _=this
_.e=a
_.f=b
_.a=c
_.b=d
_.c=e
_.d=f},
bC:function bC(a,b,c,d,e){var _=this
_.f=a
_.a=b
_.b=c
_.c=d
_.d=e},
a8:function a8(a){this.a=a},
c_:function c_(a){this.a=a},
aA:function aA(a){this.a=a},
by:function by(a){this.a=a},
bR:function bR(){},
b2:function b2(){},
cU:function cU(a){this.a=a},
c:function c(){},
v:function v(){},
j:function j(){},
cd:function cd(){},
bY:function bY(a){this.a=a},
ct:function ct(a){this.a=a},
eM(a){var s
if(typeof a=="function")throw A.b(A.x("Attempting to rewrap a JS function.",null))
s=function(b,c){return function(d){return b(c,d,arguments.length)}}(A.hk,a)
s[$.e6()]=a
return s},
hk(a,b,c){t.Z.a(a)
if(A.d(c)>=1)return a.$1(b)
return a.$0()},
dX(a,b,c,d){return d.a(a[b].apply(a,c))},
ci(a,b){var s=new A.r($.o,b.h("r<0>")),r=new A.b4(s,b.h("b4<0>"))
a.then(A.bo(new A.dx(r,b),1),A.bo(new A.dy(r),1))
return s},
dx:function dx(a,b){this.a=a
this.b=b},
dy:function dy(a){this.a=a},
as(a){var s=a.BYTES_PER_ELEMENT,r=A.cD(0,null,B.c.ag(a.byteLength,s))
return J.fi(B.b.gaI(a),a.byteOffset+0*s,r*s)},
cl:function cl(){},
ee(a){var s
switch(a.b.a.a){case 0:s=new A.c2(a)
break
case 1:s=new A.c3(a)
break
case 2:s=new A.bS(a)
break
default:s=null}return s},
S:function S(){},
c2:function c2(a){this.a=a},
c3:function c3(a){this.a=a},
bS:function bS(a){this.a=a},
hW(a){var s,r,q,p,o
for(s=a.length,r=0,q=0,p=31;p>=0;--p){if(!(p<s))return A.n(a,p)
o=a[p]
r|=o
q=B.c.aC(o-B.J[p]-q,8)&1}return r!==0&&q===1},
ij(a,b){var s,r,q,p,o
if(!A.hW(a))throw A.b(A.x("Invalid P-256 private key","bytes"))
if(b===B.m)for(s=a.length-1,r=a.$flags|0,q=0;q<s;++q,--s){p=a[q]
o=a[s]
r&2&&A.ad(a)
a[q]=o
a[s]=p}},
J:function J(a,b,c,d,e){var _=this
_.c=a
_.d=b
_.e=c
_.a=d
_.b=e},
ef(a,b){var s,r=B.b.b5(A.ch(a,"bytes",b.e,null,!1))
if(b===B.d){s=r.length
if(s===0)A.P(A.fC())
if(0>=s)return A.n(r,0)
s=r[0]!==4}else s=!1
if(s)A.P(A.x("Expected an uncompressed P-256 point","bytes"))
return new A.bB(b,r)},
bB:function bB(a,b){this.a=a
this.b=b},
b1:function b1(){},
bA:function bA(a){this.a=a
this.b=1},
a4:function a4(a,b){this.a=a
this.b=b},
U:function U(a,b){this.a=a
this.b=b},
cE:function cE(a,b,c,d,e,f,g,h,i){var _=this
_.a=a
_.b=b
_.c=c
_.e=d
_.f=e
_.r=f
_.w=g
_.x=h
_.y=i},
w:function w(a,b,c,d){var _=this
_.a=a
_.b=b
_.c=c
_.d=d},
ch(a,b,c,d,e){var s,r=a.length
if(c!=null&&r!==c)throw A.b(A.x("Expected "+A.l(c)+" bytes",b))
if(d!=null&&r>d)throw A.b(A.x("Expected at most "+A.l(d)+" bytes",b))
if(e&&r===0)throw A.b(A.x("Expected a non-empty label",b))
s=new Uint8Array(r)
A.i2(a,s,b)
return s},
i2(a,b,c){B.b.F(b,0,a)
return},
e_(a,b){var s,r,q=a.length,p=b.length,o=0
for(;;){if(!(o<q&&o<p))break
if(!(o<q))return A.n(a,o)
s=a[o]
if(!(o<p))return A.n(b,o)
r=b[o]
if(s!==r)return B.c.aJ(s,r);++o}return B.c.aJ(q,p)},
eV(a){if(a<1||a>8160)throw A.b(A.az(a,1,8160,"length",null))},
i0(a,b,c){var s="receiveInfo",r=new A.dk(c),q=r.$2(a,"sendInfo"),p=r.$2(b,s)
if(A.e_(q,p)===0)throw A.b(A.x("Direction labels must differ",s))
return new A.ba(q,p)},
dk:function dk(a){this.a=a},
fy(a,b,c){var s=a.a,r=a.I(A.d(s._EVP_KDF_CTX_new(a.I(A.d(s._EVP_KDF_fetch(0,a.l("HKDF-SHA256"),0)),new A.co()))),new A.cp()),q=b.b,p=c.b
return A.e_(q,p)<=0?A.eg(a,q,p,r,A.d(s._dh_param_size())):A.eg(a,p,q,r,A.d(s._dh_param_size()))},
eg(a,b,c,d,e){var s=a.B(4*e)
a.a._OSSL_PARAM_construct_end(s+3*e)
return new A.cn(a,b,c,d,e,s)},
cn:function cn(a,b,c,d,e,f){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.e=e
_.f=f},
co:function co(){},
cp:function cp(){},
bq(a0,a1,a2,a3){var s=0,r=A.dU(t.s),q,p=2,o=[],n=[],m,l,k,j,i,h,g,f,e,d,c,b,a
var $async$bq=A.dW(function(a4,a5){if(a4===1){o.push(a5)
s=p}for(;;)switch(s){case 0:if(!A.dM(a0.ok))throw A.b(A.M("Missing module"))
h=A.dN(a0.body)
if(a3<=0||h==null){q=null
s=1
break}m=new Uint8Array(a3)
l=A.O(h.getReader())
k=0
p=3
g=t.Y,f=t.m
case 6:s=8
return A.bk(A.ci(A.O(l.read()),f),$async$bq)
case 8:j=a5
if(A.dM(j.done)){s=7
break}i=g.a(j.value)
e=J.af(i)
d=J.af(m)
c=k
if(typeof c!=="number"){q=A.i8(c)
n=[1]
s=4
break}s=e>d-c?9:10
break
case 9:s=11
return A.bk(A.ci(A.O(l.cancel()),t.X),$async$bq)
case 11:q=null
n=[1]
s=4
break
case 10:J.fm(m,k,i)
e=k
d=J.af(i)
if(typeof e!=="number"){q=e.bq()
n=[1]
s=4
break}k=e+d
s=6
break
case 7:n.push(5)
s=4
break
case 3:n=[2]
case 4:p=2
l.releaseLock()
s=n.pop()
break
case 5:if(!J.aK(k,a3)){q=null
s=1
break}g=m
b=A
a=t.h
s=12
return A.bk(A.ci(A.O(a1.digest("SHA-256",g)),t.X),$async$bq)
case 12:f=b.ej(a.a(a5),0,null)
e=A.Z(f)
q=new A.aU(f,e.h("z(e.E)").a(new A.dz()),e.h("aU<e.E,z>")).bh(0)===a2?g:null
s=1
break
case 1:return A.dP(q,r)
case 2:return A.dO(o.at(-1),r)}})
return A.dQ($async$bq,r)},
dz:function dz(){},
fK(a){var s=A.em(a)
return A.c1(s,new A.cx(s,a),t.p)},
fJ(a,b){var s=A.em(a),r=a.d
if(b.length!==r)throw A.b(A.x("Expected "+r+" private key bytes","bytes"))
return A.c1(s,new A.cv(b,r,a,s),t.p)},
el(a,b,c){var s,r,q,p,o,n,m
if(c===0)a.C()
s=a.a
try{r=b.e
q=a.J(r)
p=a.B(r)
o=b===B.d?A.dX(s,"_EVP_PKEY_get_octet_string_param",[c,a.l("pub"),p,r,q],t.S):A.d(s._EVP_PKEY_get_raw_public_key(c,p,q))
if(!J.aK(o,1)||A.as(a.p(A.d(q),4)).getUint32(0,!0)!==r)a.C()
n=A.ef(a.p(p,r),b)
return new A.ay(s,n,c)}catch(m){s._EVP_PKEY_free(c)
throw m}},
ay:function ay(a,b,c){this.a=a
this.b=b
this.c=c},
cx:function cx(a,b){this.a=a
this.b=b},
cw:function cw(){},
cv:function cv(a,b,c,d){var _=this
_.a=a
_.b=b
_.c=c
_.d=d},
cA:function cA(a,b){this.a=a
this.b=b},
cB:function cB(a,b,c,d,e,f){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.e=e
_.f=f},
cy:function cy(){},
cz:function cz(){},
c1(a,b,c){var s,r,q,p,o=new A.N(a,A.R([],t.u))
try{r=b.$1(o)
return r}finally{for(r=o.b,q=A.bj(r).h("b_<1>"),r=new A.b_(r,q),r=new A.a1(r,r.gj(0),q.h("a1<K.E>")),q=q.h("K.E");r.t();){p=r.d
s=p==null?q.a(p):p
s.$0()}}},
N:function N(a,b){this.a=a
this.b=b},
cK:function cK(a,b,c){this.a=a
this.b=b
this.c=c},
cJ:function cJ(a,b,c){this.a=a
this.b=b
this.c=c},
fM(a){if($.dF!=null)throw A.b(A.M("OpenSSL is already initialized"))
if(A.d(a._OpenSSL_version_num())!==A.d(a._dh_openssl_version())||A.d(a._dh_param_size())<=0)throw A.b(A.aC("Incompatible OpenSSL module"))
$.dE=A.c1(a,new A.cC(a),t.q)
$.dF=a},
em(a){var s
if(!$.dE.a7(0,a))throw A.b(A.aC(a.c+" is unavailable on this platform."))
s=$.dF
s.toString
return s},
fL(a,b){var s=a.a,r=b===B.d,q=A.d(s._EVP_KEYMGMT_fetch(0,a.l(r?"EC":b.c),0)),p=A.d(s._EVP_KEYEXCH_fetch(0,a.l(r?"ECDH":b.c),0))
s._EVP_KEYMGMT_free(q)
s._EVP_KEYEXCH_free(p)
if(q!==0&&p!==0)return!0
s._ERR_clear_error()
return!1},
cC:function cC(a){this.a=a},
f0(a,b){var s=a.a,r=A.d(s._dh_param_size()),q=b?2:1,p=a.B((q+1)*r)
s._OSSL_PARAM_construct_utf8_string(p,a.l("group"),a.l("P-256"),0)
s._OSSL_PARAM_construct_end(p+q*r)
return p},
eZ(a,b,c){var s,r,q,p,o=a.a,n=a.I(A.d(o._EVP_PKEY_CTX_new_from_name(0,a.l("EC"),0)),new A.dq())
if(A.d(o._EVP_PKEY_fromdata_init(n))!==1)a.C()
s=A.f0(a,!0)
r=s+A.d(o._dh_param_size())
if(c){A.ij(a.p(b,32),B.m)
o._OSSL_PARAM_construct_BN(r,a.l("priv"),b,32)}else o._OSSL_PARAM_construct_octet_string(r,a.l("pub"),b,65)
q=a.J(0)
p=c?A.d(o._dh_keypair()):A.d(o._dh_public_key())
if(A.d(o._EVP_PKEY_fromdata(n,q,p,s))!==1){o._EVP_PKEY_free(A.as(a.p(q,4)).getUint32(0,!0))
if(c)a.C()
o._ERR_clear_error()
throw A.b(A.x("Invalid peer public key","otherPublicKey"))}return A.as(a.p(q,4)).getUint32(0,!0)},
dq:function dq(){},
hL(a,b){var s,r=$.ae(),q=b.b,p=b.c
if(q===0){if(p==null)p=null}else p=p==null?null:new Uint8Array(A.bl(p))
s=b.d
if(s==null)s=null
return r.postMessage({id:a,status:b.a.a,handle:q,bytes:p,second:s})},
ih(){$.ae().onmessage=A.eM(new A.dv())},
cf(a){return A.hq(a)},
hq(a){var s=0,r=A.dU(t.H),q,p=2,o=[],n,m,l,k,j,i
var $async$cf=A.dW(function(b,c){if(b===1){o.push(c)
s=p}for(;;)switch(s){case 0:p=4
s=7
return A.bk(A.dh(a),$async$cf)
case 7:n=c
if(n==null){$.ae().postMessage(A.cL(0,B.Q))
s=1
break}s=8
return A.bk(A.ci(A.O(v.G.createCrypto({wasmBinary:n})),t.m),$async$cf)
case 8:m=c
A.fM(m)
l=new A.bA(A.fE(t.S,t.O))
k=$.ae()
k.onmessage=A.eM(new A.dg(l))
k.postMessage(A.cL(0,l.bm()))
p=2
s=6
break
case 4:p=3
i=o.pop()
if(t.a.b(A.aq(i)))$.ae().postMessage(A.cL(0,B.v))
else $.ae().postMessage(A.cL(0,B.O))
s=6
break
case 3:s=2
break
case 6:case 1:return A.dP(q,r)
case 2:return A.dO(o.at(-1),r)}})
return A.dQ($async$cf,r)},
dh(a){var s=0,r=A.dU(t.s),q,p,o
var $async$dh=A.dW(function(b,c){if(b===1)return A.dO(c,r)
for(;;)switch(s){case 0:p=$.ae()
o=A
s=3
return A.bk(A.ci(A.O(p.fetch(a,{mode:"same-origin",redirect:"error"})),t.m),$async$dh)
case 3:q=o.bq(c,A.O(A.O(p.crypto).subtle),"aa61bc9f783c7bd243b1917178b45245955d9985568bd9943267d728de8a6fc7",1037787)
s=1
break
case 1:return A.dP(q,r)}})
return A.dQ($async$dh,r)},
dv:function dv(){},
dg:function dg(a){this.a=a},
f3(a){return v.mangledGlobalNames[a]},
cL(a,b){var s,r=b.b,q=b.c
if(r===0){if(q==null)q=null}else q=q==null?null:new Uint8Array(A.bl(q))
s=b.d
if(s==null)s=null
return{id:a,status:b.a.a,handle:r,bytes:q,second:s}}},B={}
var w=[A,J,B]
var $={}
A.dB.prototype={}
J.bD.prototype={
H(a,b){return a===b},
gn(a){return A.bU(a)},
i(a){return"Instance of '"+A.bV(a)+"'"},
gk(a){return A.am(A.dR(this))}}
J.bF.prototype={
i(a){return String(a)},
gn(a){return a?519018:218159},
gk(a){return A.am(t.y)},
$ih:1,
$icg:1}
J.aQ.prototype={
H(a,b){return null==b},
i(a){return"null"},
gn(a){return 0},
$ih:1}
J.aR.prototype={$ik:1}
J.a0.prototype={
gn(a){return 0},
i(a){return String(a)}}
J.bT.prototype={}
J.b3.prototype={}
J.T.prototype={
i(a){var s=a[$.f5()]
if(s==null)s=a[$.e6()]
if(s==null)return this.aN(a)
return"JavaScript function for "+J.br(s)},
$iag:1}
J.au.prototype={
gn(a){return 0},
i(a){return String(a)}}
J.av.prototype={
gn(a){return 0},
i(a){return String(a)}}
J.q.prototype={
m(a,b){A.bj(a).c.a(b)
a.$flags&1&&A.ad(a,29)
a.push(b)},
G(a,b){if(!(b>=0&&b<a.length))return A.n(a,b)
return a[b]},
i(a){return A.dA(a,"[","]")},
gE(a){return new J.bs(a,a.length,A.bj(a).h("bs<1>"))},
gn(a){return A.bU(a)},
gj(a){return a.length},
A(a,b,c){A.bj(a).c.a(c)
a.$flags&2&&A.ad(a)
if(!(b>=0&&b<a.length))throw A.b(A.e0(a,b))
a[b]=c},
$ic:1,
$if:1}
J.bE.prototype={
bp(a){var s,r,q
if(!Array.isArray(a))return null
s=a.$flags|0
if((s&4)!==0)r="const, "
else if((s&2)!==0)r="unmodifiable, "
else r=(s&1)!==0?"fixed, ":""
q="Instance of '"+A.bV(a)+"'"
if(r==="")return q
return q+" ("+r+"length: "+a.length+")"}}
J.cq.prototype={}
J.bs.prototype={
gv(){var s=this.d
return s==null?this.$ti.c.a(s):s},
t(){var s,r=this,q=r.a,p=q.length
if(r.b!==p){q=A.e5(q)
throw A.b(q)}s=r.c
if(s>=p){r.d=null
return!1}r.d=q[s]
r.c=s+1
return!0}}
J.bH.prototype={
aJ(a,b){var s
if(a<b)return-1
else if(a>b)return 1
else if(a===b){if(a===0){s=B.c.gab(b)
if(this.gab(a)===s)return 0
if(this.gab(a))return-1
return 1}return 0}else if(isNaN(a)){if(isNaN(b))return 0
return 1}else return-1},
gab(a){return a===0?1/a<0:a<0},
bo(a,b){var s,r,q,p,o
if(b<2||b>36)throw A.b(A.az(b,2,36,"radix",null))
s=a.toString(b)
r=s.length
q=r-1
if(!(q>=0))return A.n(s,q)
if(s.charCodeAt(q)!==41)return s
p=/^([\da-z]+)(?:\.([\da-z]+))?\(e\+(\d+)\)$/.exec(s)
if(p==null)A.P(A.aC("Unexpected toString result: "+s))
r=p.length
if(1>=r)return A.n(p,1)
s=p[1]
if(3>=r)return A.n(p,3)
o=+p[3]
r=p[2]
if(r!=null){s+=r
o-=r.length}return s+B.p.ad("0",o)},
i(a){if(a===0&&1/a<0)return"-0.0"
else return""+a},
gn(a){var s,r,q,p,o=a|0
if(a===o)return o&536870911
s=Math.abs(a)
r=Math.log(s)/0.6931471805599453|0
q=Math.pow(2,r)
p=s<1?s/q:q/s
return((p*9007199254740992|0)+(p*3542243181176521|0))*599197+r*1259&536870911},
ag(a,b){if((a|0)===a)if(b>=1||b<-1)return a/b|0
return this.b4(a,b)},
b4(a,b){var s=a/b
if(s>=-2147483648&&s<=2147483647)return s|0
if(s>0){if(s!==1/0)return Math.floor(s)}else if(s>-1/0)return Math.ceil(s)
throw A.b(A.aC("Result of truncating division is "+A.l(s)+": "+A.l(a)+" ~/ "+b))},
aC(a,b){var s
if(a>0)s=this.b3(a,b)
else{s=b>31?31:b
s=a>>s>>>0}return s},
b3(a,b){return b>31?0:a>>>b},
gk(a){return A.am(t.o)},
$ii:1,
$iap:1}
J.aP.prototype={
gk(a){return A.am(t.S)},
$ih:1,
$ia:1}
J.bG.prototype={
gk(a){return A.am(t.i)},
$ih:1}
J.at.prototype={
ad(a,b){var s,r
if(0>=b)return""
if(b===1||a.length===0)return a
if(b!==b>>>0)throw A.b(B.D)
for(s=a,r="";;){if((b&1)===1)r=s+r
b=b>>>1
if(b===0)break
s+=s}return r},
bk(a,b,c){var s=b-a.length
if(s<=0)return a
return this.ad(c,s)+a},
i(a){return a},
gn(a){var s,r,q
for(s=a.length,r=0,q=0;q<s;++q){r=r+a.charCodeAt(q)&536870911
r=r+((r&524287)<<10)&536870911
r^=r>>6}r=r+((r&67108863)<<3)&536870911
r^=r>>11
return r+((r&16383)<<15)&536870911},
gk(a){return A.am(t.N)},
gj(a){return a.length},
$ih:1,
$iz:1}
A.aw.prototype={
i(a){return"LateInitializationError: "+this.a}}
A.bx.prototype={
gj(a){return this.a.length},
q(a,b){var s=this.a
if(!(b>=0&&b<s.length))return A.n(s,b)
return s.charCodeAt(b)}}
A.cF.prototype={}
A.aN.prototype={}
A.K.prototype={
gE(a){var s=this
return new A.a1(s,s.gj(s),A.ab(s).h("a1<K.E>"))},
bh(a){var s,r,q=this,p=q.gj(q)
for(s=0,r="";s<p;++s){r+=A.l(q.G(0,s))
if(p!==q.gj(q))throw A.b(A.bz(q))}return r.charCodeAt(0)==0?r:r}}
A.a1.prototype={
gv(){var s=this.d
return s==null?this.$ti.c.a(s):s},
t(){var s,r=this,q=r.a,p=J.dm(q),o=p.gj(q)
if(r.b!==o)throw A.b(A.bz(q))
s=r.c
if(s>=o){r.d=null
return!1}r.d=p.G(q,s);++r.c
return!0}}
A.aU.prototype={
gj(a){return J.af(this.a)},
G(a,b){return this.b.$1(J.fh(this.a,b))}}
A.y.prototype={}
A.a7.prototype={
A(a,b,c){A.ab(this).h("a7.E").a(c)
throw A.b(A.aC("Cannot modify an unmodifiable list"))},
N(a,b,c,d){A.ab(this).h("c<a7.E>").a(d)
throw A.b(A.aC("Cannot modify an unmodifiable list"))}}
A.aB.prototype={}
A.b_.prototype={
gj(a){return J.af(this.a)},
G(a,b){var s=this.a,r=J.dm(s)
return r.G(s,r.gj(s)-1-b)}}
A.ba.prototype={$r:"+(1,2)",$s:1}
A.bb.prototype={$r:"+first,second(1,2)",$s:2}
A.c9.prototype={
gv(){var s=this.d
return s==null?this.$ti.c.a(s):s},
t(){var s=this,r=s.c
if(r>=s.b){s.d=null
return!1}s.d=s.a[r]
s.c=r+1
return!0}}
A.aL.prototype={}
A.aM.prototype={
gj(a){return this.b},
gE(a){var s,r=this,q=r.$keys
if(q==null){q=Object.keys(r.a)
r.$keys=q}s=q
return new A.c9(s,s.length,r.$ti.h("c9<1>"))},
a7(a,b){return!1}}
A.b0.prototype={}
A.cH.prototype={
D(a){var s,r,q=this,p=new RegExp(q.a).exec(a)
if(p==null)return null
s=Object.create(null)
r=q.b
if(r!==-1)s.arguments=p[r+1]
r=q.c
if(r!==-1)s.argumentsExpr=p[r+1]
r=q.d
if(r!==-1)s.expr=p[r+1]
r=q.e
if(r!==-1)s.method=p[r+1]
r=q.f
if(r!==-1)s.receiver=p[r+1]
return s}}
A.aY.prototype={
i(a){return"Null check operator used on a null value"}}
A.bI.prototype={
i(a){var s,r=this,q="NoSuchMethodError: method not found: '",p=r.b
if(p==null)return"NoSuchMethodError: "+r.a
s=r.c
if(s==null)return q+p+"' ("+r.a+")"
return q+p+"' on '"+s+"' ("+r.a+")"}}
A.c0.prototype={
i(a){var s=this.a
return s.length===0?"Error":"Error: "+s}}
A.cu.prototype={
i(a){return"Throw of null ('"+(this.a===null?"null":"undefined")+"' from JavaScript)"}}
A.aO.prototype={}
A.bd.prototype={
i(a){var s,r=this.b
if(r!=null)return r
r=this.a
s=r!==null&&typeof r==="object"?r.stack:null
return this.b=s==null?"":s},
$ia6:1}
A.a_.prototype={
i(a){var s=this.constructor,r=s==null?null:s.name
return"Closure '"+A.f4(r==null?"unknown":r)+"'"},
$iag:1,
gbr(){return this},
$C:"$1",
$R:1,
$D:null}
A.bv.prototype={$C:"$0",$R:0}
A.bw.prototype={$C:"$2",$R:2}
A.bZ.prototype={}
A.bX.prototype={
i(a){var s=this.$static_name
if(s==null)return"Closure of unknown static method"
return"Closure '"+A.f4(s)+"'"}}
A.ar.prototype={
H(a,b){if(b==null)return!1
if(this===b)return!0
if(!(b instanceof A.ar))return!1
return this.$_target===b.$_target&&this.a===b.a},
gn(a){return(A.f_(this.a)^A.bU(this.$_target))>>>0},
i(a){return"Closure '"+this.$_name+"' of "+("Instance of '"+A.bV(this.a)+"'")}}
A.bW.prototype={
i(a){return"RuntimeError: "+this.a}}
A.aS.prototype={
gj(a){return this.a},
q(a,b){var s,r,q,p,o=null
if(typeof b=="string"){s=this.b
if(s==null)return o
r=s[b]
q=r==null?o:r.b
return q}else if(typeof b=="number"&&(b&0x3fffffff)===b){p=this.c
if(p==null)return o
r=p[b]
q=r==null?o:r.b
return q}else return this.bf(b)},
bf(a){var s,r,q=this.d
if(q==null)return null
s=this.aX(q,a)
r=this.a9(s,a)
if(r<0)return null
return s[r].b},
A(a,b,c){var s,r,q,p,o,n,m=this,l=A.ab(m)
l.c.a(b)
l.y[1].a(c)
if(typeof b=="string"){s=m.b
m.ah(s==null?m.b=m.a0():s,b,c)}else if(typeof b=="number"&&(b&0x3fffffff)===b){r=m.c
m.ah(r==null?m.c=m.a0():r,b,c)}else{q=m.d
if(q==null)q=m.d=m.a0()
p=m.a8(b)
o=q[p]
if(o==null)q[p]=[m.a1(b,c)]
else{n=m.a9(o,b)
if(n>=0)o[n].b=c
else o.push(m.a1(b,c))}}},
bn(a,b){if((b&0x3fffffff)===b)return this.b_(this.c,b)
else return this.bg(b)},
bg(a){var s,r,q,p,o=this,n=o.d
if(n==null)return null
s=o.a8(a)
r=n[s]
q=o.a9(r,a)
if(q<0)return null
p=r.splice(q,1)[0]
o.aF(p)
if(r.length===0)delete n[s]
return p.b},
bc(a,b){var s,r,q=this
A.ab(q).h("~(1,2)").a(b)
s=q.e
r=q.r
while(s!=null){b.$2(s.a,s.b)
if(r!==q.r)throw A.b(A.bz(q))
s=s.c}},
ah(a,b,c){var s,r=A.ab(this)
r.c.a(b)
r.y[1].a(c)
s=a[b]
if(s==null)a[b]=this.a1(b,c)
else s.b=c},
b_(a,b){var s
if(a==null)return null
s=a[b]
if(s==null)return null
this.aF(s)
delete a[b]
return s.b},
au(){this.r=this.r+1&1073741823},
a1(a,b){var s=this,r=A.ab(s),q=new A.cr(r.c.a(a),r.y[1].a(b))
if(s.e==null)s.e=s.f=q
else{r=s.f
r.toString
q.d=r
s.f=r.c=q}++s.a
s.au()
return q},
aF(a){var s=this,r=a.d,q=a.c
if(r==null)s.e=q
else r.c=q
if(q==null)s.f=r
else q.d=r;--s.a
s.au()},
a8(a){return J.A(a)&1073741823},
aX(a,b){return a[this.a8(b)]},
a9(a,b){var s,r
if(a==null)return-1
s=a.length
for(r=0;r<s;++r)if(J.aK(a[r].a,b))return r
return-1},
i(a){return A.ei(this)},
a0(){var s=Object.create(null)
s["<non-identifier-key>"]=s
delete s["<non-identifier-key>"]
return s}}
A.cr.prototype={}
A.dr.prototype={
$1(a){return this.a(a)},
$S:8}
A.ds.prototype={
$2(a,b){return this.a(a,b)},
$S:9}
A.dt.prototype={
$1(a){return this.a(A.aE(a))},
$S:10}
A.a9.prototype={
i(a){return this.aE(!1)},
aE(a){var s,r,q,p,o,n=this.aW(),m=this.aq(),l=(a?"Record ":"")+"("
for(s=n.length,r="",q=0;q<s;++q,r=", "){l+=r
p=n[q]
if(typeof p=="string")l=l+p+": "
if(!(q<m.length))return A.n(m,q)
o=m[q]
l=a?l+A.eo(o):l+A.l(o)}l+=")"
return l.charCodeAt(0)==0?l:l},
aW(){var s,r=this.$s
while($.d5.length<=r)B.a.m($.d5,null)
s=$.d5[r]
if(s==null){s=this.aS()
B.a.A($.d5,r,s)}return s},
aS(){var s,r,q,p=this.$r,o=p.indexOf("("),n=p.substring(1,o),m=p.substring(o),l=m==="()"?0:m.replace(/[^,]/g,"").length+1,k=A.R(new Array(l),t.f)
for(s=0;s<l;++s)k[s]=s
if(n!==""){r=n.split(",")
s=r.length
for(q=l;s>0;){--q;--s
B.a.A(k,q,r[s])}}k=A.fG(k,!1,t.K)
k.$flags=3
return k}}
A.ak.prototype={
aq(){return[this.a,this.b]},
H(a,b){if(b==null)return!1
return b instanceof A.ak&&this.$s===b.$s&&J.aK(this.a,b.a)&&J.aK(this.b,b.b)},
gn(a){return A.ek(this.$s,this.a,this.b,B.e)}}
A.cS.prototype={
L(){var s=this.b
if(s===this)throw A.b(new A.aw("Local '' has not been initialized."))
return s},
sT(a){if(this.b!==this)throw A.b(new A.aw("Local '' has already been initialized."))
this.b=a}}
A.a2.prototype={
gk(a){return B.Y},
aH(a,b,c){A.df(a,b,c)
return c==null?new Uint8Array(a,b):new Uint8Array(a,b,c)},
aG(a,b,c){A.df(a,b,c)
return c==null?new DataView(a,b):new DataView(a,b,c)},
$ih:1,
$ia2:1}
A.ax.prototype={$iax:1}
A.aW.prototype={
gaI(a){if(((a.$flags|0)&2)!==0)return new A.da(a.buffer)
else return a.buffer},
aY(a,b,c,d){var s=A.az(b,0,c,d,null)
throw A.b(s)},
al(a,b,c,d){if(b>>>0!==b||b>c)this.aY(a,b,c,d)}}
A.da.prototype={
aH(a,b,c){var s=A.ej(this.a,b,c)
s.$flags=3
return s},
aG(a,b,c){var s=A.fH(this.a,b,c)
s.$flags=3
return s}}
A.bJ.prototype={
gk(a){return B.Z},
$ih:1}
A.u.prototype={
gj(a){return a.length},
b2(a,b,c,d,e){var s,r,q=a.length
this.al(a,b,q,"start")
this.al(a,c,q,"end")
if(b>c)throw A.b(A.az(b,0,c,null,null))
s=c-b
r=d.length
if(r-e<s)throw A.b(A.M("Not enough elements"))
if(e!==0||r!==s)d=d.subarray(e,e+s)
a.set(d,b)},
$iB:1}
A.aV.prototype={
q(a,b){A.Y(b,a,a.length)
return a[b]},
A(a,b,c){A.eH(c)
a.$flags&2&&A.ad(a)
A.Y(b,a,a.length)
a[b]=c},
N(a,b,c,d){t.k.a(d)
a.$flags&2&&A.ad(a,5)
this.af(a,b,c,d,0)},
$ic:1,
$if:1}
A.C.prototype={
A(a,b,c){A.d(c)
a.$flags&2&&A.ad(a)
A.Y(b,a,a.length)
a[b]=c},
N(a,b,c,d){t.c.a(d)
a.$flags&2&&A.ad(a,5)
if(t.E.b(d)){this.b2(a,b,c,d,0)
return}this.af(a,b,c,d,0)},
$ic:1,
$if:1}
A.bK.prototype={
gk(a){return B.a_},
$ih:1}
A.bL.prototype={
gk(a){return B.a0},
$ih:1}
A.bM.prototype={
gk(a){return B.a1},
q(a,b){A.Y(b,a,a.length)
return a[b]},
$ih:1}
A.bN.prototype={
gk(a){return B.a2},
q(a,b){A.Y(b,a,a.length)
return a[b]},
$ih:1}
A.bO.prototype={
gk(a){return B.a3},
q(a,b){A.Y(b,a,a.length)
return a[b]},
$ih:1}
A.bP.prototype={
gk(a){return B.a5},
q(a,b){A.Y(b,a,a.length)
return a[b]},
$ih:1}
A.bQ.prototype={
gk(a){return B.a6},
q(a,b){A.Y(b,a,a.length)
return a[b]},
$ih:1}
A.aX.prototype={
gk(a){return B.a7},
gj(a){return a.length},
q(a,b){A.Y(b,a,a.length)
return a[b]},
$ih:1}
A.a3.prototype={
gk(a){return B.a8},
gj(a){return a.length},
q(a,b){A.Y(b,a,a.length)
return a[b]},
b5(a){var s
if(((a.$flags|0)&2)!==0)return a
s=new Uint8Array(a.buffer,a.byteOffset,a.length)
s.$flags=3
return s},
$ih:1,
$ia3:1,
$iD:1}
A.b6.prototype={}
A.b7.prototype={}
A.b8.prototype={}
A.b9.prototype={}
A.L.prototype={
h(a){return A.bi(v.typeUniverse,this,a)},
u(a){return A.eE(v.typeUniverse,this,a)}}
A.c8.prototype={}
A.d8.prototype={
i(a){return A.E(this.a,null)}}
A.c7.prototype={
i(a){return this.a}}
A.be.prototype={$iW:1}
A.cP.prototype={
$1(a){var s=this.a,r=s.a
s.a=null
r.$0()},
$S:4}
A.cO.prototype={
$1(a){var s,r
this.a.a=t.M.a(a)
s=this.b
r=this.c
s.firstChild?s.removeChild(r):s.appendChild(r)},
$S:11}
A.cQ.prototype={
$0(){this.a.$0()},
$S:5}
A.cR.prototype={
$0(){this.a.$0()},
$S:5}
A.d6.prototype={
aO(a,b){if(self.setTimeout!=null)self.setTimeout(A.bo(new A.d7(this,b),0),a)
else throw A.b(A.aC("`setTimeout()` not found."))}}
A.d7.prototype={
$0(){this.b.$0()},
$S:0}
A.c4.prototype={
a5(a){var s,r=this,q=r.$ti
q.h("1/?").a(a)
if(a==null)a=q.c.a(a)
if(!r.b)r.a.aj(a)
else{s=r.a
if(q.h("ah<1>").b(a))s.ak(a)
else s.an(a)}},
a6(a,b){var s
if(b==null)b=A.ck(a)
s=this.a
if(this.b)s.X(new A.G(a,b))
else s.V(new A.G(a,b))}}
A.dd.prototype={
$1(a){return this.a.$2(0,a)},
$S:2}
A.de.prototype={
$2(a,b){this.a.$2(1,new A.aO(a,t.l.a(b)))},
$S:12}
A.dj.prototype={
$2(a,b){this.a(A.d(a),b)},
$S:13}
A.G.prototype={
i(a){return A.l(this.a)},
$im:1,
gK(){return this.b}}
A.c6.prototype={
a6(a,b){var s=this.a
if((s.a&30)!==0)throw A.b(A.M("Future already completed"))
s.V(A.hv(a,b))},
aK(a){return this.a6(a,null)}}
A.b4.prototype={
a5(a){var s,r=this.$ti
r.h("1/?").a(a)
s=this.a
if((s.a&30)!==0)throw A.b(A.M("Future already completed"))
s.aj(r.h("1/").a(a))}}
A.ai.prototype={
bi(a){var s
if((this.c&15)!==6)return!0
s=this.b.b
return s.a3(s,t.w.a(this.d),a.a,t.y,t.K)},
be(a){var s,r=this,q=r.e,p=null,o=t.z,n=t.K,m=a.a,l=r.b.b
if(t.Q.b(q))p=l.b0(l,q,m,a.b,o,n,t.l)
else p=l.a3(l,t.v.a(q),m,o,n)
try{o=r.$ti.h("2/").a(p)
return o}catch(s){if(t.r.b(A.aq(s))){if((r.c&1)!==0)throw A.b(A.x("The error handler of Future.then must return a value of the returned future's type","onError"))
throw A.b(A.x("The error handler of Future.catchError must return a value of the future's type","onError"))}else throw s}}}
A.r.prototype={
aM(a,b,c){var s,r,q,p=this.$ti
p.u(c).h("1/(2)").a(a)
s=$.o
if(s===B.f){if(b!=null&&!t.Q.b(b)&&!t.v.b(b))throw A.b(A.e8(b,"onError",u.c))}else{r=p.c
a=s.az(s,c.h("@<0/>").u(r).h("1(2)").a(a),c.h("0/"),r)
if(b!=null)b=A.hK(b,s)}q=new A.r(s,c.h("r<0>"))
r=b==null?1:3
this.U(new A.ai(q,r,a,b,p.h("@<1>").u(c).h("ai<1,2>")))
return q},
aD(a,b,c){var s,r=this.$ti
r.u(c).h("1/(2)").a(a)
s=new A.r($.o,c.h("r<0>"))
this.U(new A.ai(s,19,a,b,r.h("@<1>").u(c).h("ai<1,2>")))
return s},
b1(a){this.a=this.a&1|16
this.c=a},
O(a){this.a=a.a&30|this.a&1
this.c=a.c},
U(a){var s,r=this,q=r.a
if(q<=3){a.a=t.F.a(r.c)
r.c=a}else{if((q&4)!==0){s=t._.a(r.c)
if((s.a&24)===0){s.U(a)
return}r.O(s)}q=r.b
q.M(q,new A.cV(r,a))}},
av(a){var s,r,q,p,o,n,m=this,l={}
l.a=a
if(a==null)return
s=m.a
if(s<=3){r=t.F.a(m.c)
m.c=a
if(r!=null){q=a.a
for(p=a;q!=null;p=q,q=o)o=q.a
p.a=r}}else{if((s&4)!==0){n=t._.a(m.c)
if((n.a&24)===0){n.av(a)
return}m.O(n)}l.a=m.R(a)
s=m.b
s.M(s,new A.cZ(l,m))}},
P(){var s=t.F.a(this.c)
this.c=null
return this.R(s)},
R(a){var s,r,q
for(s=a,r=null;s!=null;r=s,s=q){q=s.a
s.a=r}return r},
an(a){var s,r=this
r.$ti.c.a(a)
s=r.P()
r.a=8
r.c=a
A.aD(r,s)},
aR(a){var s=this.P()
this.O(a)
A.aD(this,s)},
X(a){var s=this.P()
this.b1(a)
A.aD(this,s)},
aj(a){var s=this.$ti
s.h("1/").a(a)
if(s.h("ah<1>").b(a)){this.ak(a)
return}this.aQ(a)},
aQ(a){var s,r=this
r.$ti.c.a(a)
r.a^=2
s=r.b
s.M(s,new A.cX(r,a))},
ak(a){A.dI(this.$ti.h("ah<1>").a(a),this,!1)
return},
V(a){var s
this.a^=2
s=this.b
s.M(s,new A.cW(this,a))},
$iah:1}
A.cV.prototype={
$0(){A.aD(this.a,this.b)},
$S:0}
A.cZ.prototype={
$0(){A.aD(this.b,this.a.a)},
$S:0}
A.cY.prototype={
$0(){A.dI(this.a.a,this.b,!0)},
$S:0}
A.cX.prototype={
$0(){this.a.an(this.b)},
$S:0}
A.cW.prototype={
$0(){this.a.X(this.b)},
$S:0}
A.d1.prototype={
$0(){var s,r,q,p,o,n,m,l,k=this,j=null
try{q=k.a.a
p=q.b.b
j=p.aB(p,t.x.a(q.d),t.z)}catch(o){s=A.aq(o)
r=A.aI(o)
if(k.c&&t.n.a(k.b.a.c).a===s){q=k.a
q.c=t.n.a(k.b.a.c)}else{q=s
p=r
if(p==null)p=A.ck(q)
n=k.a
n.c=new A.G(q,p)
q=n}q.b=!0
return}if(j instanceof A.r&&(j.a&24)!==0){if((j.a&16)!==0){q=k.a
q.c=t.n.a(j.c)
q.b=!0}return}if(j instanceof A.r){m=k.b.a
l=new A.r(m.b,m.$ti)
j.aM(new A.d2(l,m),new A.d3(l),t.H)
q=k.a
q.c=l
q.b=!1}},
$S:0}
A.d2.prototype={
$1(a){this.a.aR(this.b)},
$S:4}
A.d3.prototype={
$2(a,b){A.ce(a)
t.l.a(b)
this.a.X(new A.G(a,b))},
$S:14}
A.d0.prototype={
$0(){var s,r,q,p,o,n,m,l,k
try{q=this.a
p=q.a
o=p.$ti
n=o.c
m=n.a(this.b)
l=p.b.b
q.c=l.a3(l,o.h("2/(1)").a(p.d),m,o.h("2/"),n)}catch(k){s=A.aq(k)
r=A.aI(k)
q=s
p=r
if(p==null)p=A.ck(q)
o=this.a
o.c=new A.G(q,p)
o.b=!0}},
$S:0}
A.d_.prototype={
$0(){var s,r,q,p,o,n,m,l=this
try{s=t.n.a(l.a.a.c)
p=l.b
if(p.a.bi(s)&&p.a.e!=null){p.c=p.a.be(s)
p.b=!1}}catch(o){r=A.aq(o)
q=A.aI(o)
p=t.n.a(l.a.a.c)
if(p.a===r){n=l.b
n.c=p
p=n}else{p=r
n=q
if(n==null)n=A.ck(p)
m=l.b
m.c=new A.G(p,n)
p=m}p.b=!0}},
$S:0}
A.c5.prototype={}
A.cc.prototype={}
A.cM.prototype={
b6(a,b){return new A.cN(this,this.aZ(this,b.h("0()").a(a),b),b)},
ar(a,b,c){var s,r,q,p,o,n,m,l
t.l.a(c)
s=null
if(s==null){A.hM(b,c)
return}r=s.gac()
q=r.gbs()
p=$.o
try{$.o=q
s.bd(r,r.ga2(),a,b,c)
$.o=p}catch(m){o=A.aq(m)
n=A.aI(m)
$.o=p
l=b===o?c:n
q.ar(r,o,l)}},
aB(a,b,c){var s,r,q
c.h("0()").a(b)
r=$.o
if(r===a)return b.$0()
s=r
$.o=a
try{r=b.$0()
return r}finally{$.o=s}q=null.gac()
return null.bt(q,q.ga2(),a,b)},
a3(a,b,c,d,e){var s,r,q
d.h("@<0>").u(e).h("1(2)").a(b)
e.a(c)
r=$.o
if(r===a)return b.$1(c)
s=r
$.o=a
try{r=b.$1(c)
return r}finally{$.o=s}q=null.gac()
return null.bd(q,q.ga2(),a,b,c)},
b0(a,b,c,d,e,f,g){var s,r,q
e.h("@<0>").u(f).u(g).h("1(2,3)").a(b)
f.a(c)
g.a(d)
r=$.o
if(r===a)return b.$2(c,d)
s=r
$.o=a
try{r=b.$2(c,d)
return r}finally{$.o=s}q=null.gac()
return null.bu(q,q.ga2(),a,b,c,d)},
aZ(a,b,c){c.h("0()").a(b)
return b},
az(a,b,c,d){c.h("@<0>").u(d).h("1(2)").a(b)
return b},
aw(a,b,c,d,e){c.h("@<0>").u(d).u(e).h("1(2,3)").a(b)
return b},
aU(a,b,c){return null},
M(a,b){A.hN(a,t.M.a(b))
return}}
A.cN.prototype={
$0(){var s=this.a
return s.aB(s,this.b,this.c)},
$S(){return this.c.h("0()")}}
A.di.prototype={
$0(){A.fv(this.a,this.b)},
$S:0}
A.b5.prototype={
gE(a){var s=this,r=new A.cb(s,s.r,s.$ti.h("cb<1>"))
r.c=s.e
return r},
gj(a){return this.a},
a7(a,b){var s=this.aT(b)
return s},
aT(a){var s=this.d
if(s==null)return!1
return this.ap(s[a.gn(0)&1073741823],a)>=0},
m(a,b){var s,r,q=this
q.$ti.c.a(b)
if(typeof b=="string"&&b!=="__proto__"){s=q.b
return q.am(s==null?q.b=A.dJ():s,b)}else if(typeof b=="number"&&(b&1073741823)===b){r=q.c
return q.am(r==null?q.c=A.dJ():r,b)}else return q.aP(b)},
aP(a){var s,r,q,p=this
p.$ti.c.a(a)
s=p.d
if(s==null)s=p.d=A.dJ()
r=J.A(a)&1073741823
q=s[r]
if(q==null)s[r]=[p.W(a)]
else{if(p.ap(q,a)>=0)return!1
q.push(p.W(a))}return!0},
am(a,b){this.$ti.c.a(b)
if(t.c8.a(a[b])!=null)return!1
a[b]=this.W(b)
return!0},
W(a){var s=this,r=new A.ca(s.$ti.c.a(a))
if(s.e==null)s.e=s.f=r
else s.f=s.f.b=r;++s.a
s.r=s.r+1&1073741823
return r},
ap(a,b){var s,r
if(a==null)return-1
s=a.length
for(r=0;r<s;++r)if(J.aK(a[r].a,b))return r
return-1}}
A.ca.prototype={}
A.cb.prototype={
gv(){var s=this.d
return s==null?this.$ti.c.a(s):s},
t(){var s=this,r=s.c,q=s.a
if(s.b!==q.r)throw A.b(A.bz(q))
else if(r==null){s.d=null
return!1}else{s.d=s.$ti.h("1?").a(r.a)
s.c=r.b
return!0}}}
A.e.prototype={
gE(a){return new A.a1(a,this.gj(a),A.Z(a).h("a1<e.E>"))},
G(a,b){return this.q(a,b)},
S(a,b,c,d){var s,r,q=A.Z(a)
q.h("e.E?").a(d)
s=d==null?q.h("e.E").a(d):d
A.cD(b,c,this.gj(a))
for(r=b;r<c;++r)this.A(a,r,s)},
ae(a,b,c,d,e){var s,r,q
A.Z(a).h("c<e.E>").a(d)
A.cD(b,c,this.gj(a))
s=c-b
if(s===0)return
A.eq(e,"skipCount")
r=J.dm(d)
if(e+s>r.gj(d))throw A.b(A.M("Too few elements"))
if(e<b)for(q=s-1;q>=0;--q)this.A(a,b+q,r.q(d,e+q))
else for(q=0;q<s;++q)this.A(a,b+q,r.q(d,e+q))},
N(a,b,c,d){return this.ae(a,b,c,d,0)},
F(a,b,c){A.Z(a).h("c<e.E>").a(c)
this.N(a,b,b+J.af(c),c)},
i(a){return A.dA(a,"[","]")},
$ic:1,
$if:1}
A.aT.prototype={
gj(a){return this.a},
i(a){return A.ei(this)},
$idD:1}
A.cs.prototype={
$2(a,b){var s,r=this.a
if(!r.a)this.b.a+=", "
r.a=!1
r=this.b
s=A.l(a)
r.a=(r.a+=s)+": "
s=A.l(b)
r.a+=s},
$S:15}
A.a5.prototype={
i(a){return A.dA(this,"{","}")},
$ic:1}
A.bc.prototype={}
A.cT.prototype={
i(a){return this.Y()}}
A.m.prototype={
gK(){return A.fN(this)}}
A.bt.prototype={
i(a){var s=this.a
if(s!=null)return"Assertion failed: "+A.cm(s)
return"Assertion failed"}}
A.W.prototype={}
A.I.prototype={
ga_(){return"Invalid argument"+(!this.a?"(s)":"")},
gZ(){return""},
i(a){var s=this,r=s.c,q=r==null?"":" ("+r+")",p=s.d,o=p==null?"":": "+A.l(p),n=s.ga_()+q+o
if(!s.a)return n
return n+s.gZ()+": "+A.cm(s.gaa())},
gaa(){return this.b}}
A.aZ.prototype={
gaa(){return A.eI(this.b)},
ga_(){return"RangeError"},
gZ(){var s,r=this.e,q=this.f
if(r==null)s=q!=null?": Not less than or equal to "+A.l(q):""
else if(q==null)s=": Not greater than or equal to "+A.l(r)
else if(q>r)s=": Not in inclusive range "+A.l(r)+".."+A.l(q)
else s=q<r?": Valid value range is empty":": Only valid value is "+A.l(r)
return s}}
A.bC.prototype={
gaa(){return A.d(this.b)},
ga_(){return"RangeError"},
gZ(){if(A.d(this.b)<0)return": index must not be negative"
var s=this.f
if(s===0)return": no indices are valid"
return": index should be less than "+s},
gj(a){return this.f}}
A.a8.prototype={
i(a){return"Unsupported operation: "+this.a}}
A.c_.prototype={
i(a){return"UnimplementedError: "+this.a},
$ia8:1}
A.aA.prototype={
i(a){return"Bad state: "+this.a}}
A.by.prototype={
i(a){var s=this.a
if(s==null)return"Concurrent modification during iteration."
return"Concurrent modification during iteration: "+A.cm(s)+"."}}
A.bR.prototype={
i(a){return"Out of Memory"},
gK(){return null},
$im:1}
A.b2.prototype={
i(a){return"Stack Overflow"},
gK(){return null},
$im:1}
A.cU.prototype={
i(a){return"Exception: "+this.a}}
A.c.prototype={
gj(a){var s,r=this.gE(this)
for(s=0;r.t();)++s
return s},
G(a,b){var s,r
A.eq(b,"index")
s=this.gE(this)
for(r=b;s.t();){if(r===0)return s.gv();--r}throw A.b(A.eh(b,b-r,this,"index"))},
i(a){return A.fD(this,"(",")")}}
A.v.prototype={
gn(a){return A.j.prototype.gn.call(this,0)},
i(a){return"null"}}
A.j.prototype={$ij:1,
H(a,b){return this===b},
gn(a){return A.bU(this)},
i(a){return"Instance of '"+A.bV(this)+"'"},
gk(a){return A.i6(this)},
toString(){return this.i(this)}}
A.cd.prototype={
i(a){return""},
$ia6:1}
A.bY.prototype={
gj(a){return this.a.length},
i(a){var s=this.a
return s.charCodeAt(0)==0?s:s}}
A.ct.prototype={
i(a){return"Promise was rejected with a value of `"+(this.a?"undefined":"null")+"`."}}
A.dx.prototype={
$1(a){return this.a.a5(this.b.h("0/?").a(a))},
$S:2}
A.dy.prototype={
$1(a){if(a==null)return this.a.aK(new A.ct(a===undefined))
return this.a.aK(a)},
$S:2}
A.cl.prototype={}
A.S.prototype={}
A.c2.prototype={}
A.c3.prototype={}
A.bS.prototype={}
A.J.prototype={
Y(){return"EcdhCurve."+this.b}}
A.bB.prototype={
H(a,b){if(b==null)return!1
return b instanceof A.bB&&b.a===this.a&&A.e_(this.b,b.b)===0},
gn(a){return A.ek(this.a,A.fI(this.b),B.e,B.e)},
i(a){return"EcdhPublicKey("+this.a.c+")"}}
A.b1.prototype={
ba(a,b,c){var s,r,q
t.a0.a(c)
s=A.fX()
try{s.sT(this.aV(b))}catch(r){q=A.aq(r)
if(t.a.b(q))s.sT(B.v)
else if(q instanceof A.I)s.sT(B.R)
else if(q instanceof A.aA)s.sT(B.u)
else throw r}finally{q=b.r
if(q!=null)B.b.S(q,0,q.length,0)}try{c.$2(a,s.L())}finally{q=b.a
if(q===B.r||q===B.k){q=s.L().c
if(q!=null)B.b.S(q,0,s.L().c.length,0)
q=s.L().d
if(q!=null)B.b.S(q,0,s.L().d.length,0)}}},
aV(a){var s,r,q=this,p=a.b
switch(a.a.a){case 0:case 1:s=q.bj(a)
r=q.b++
q.a.A(0,r,s)
return new A.w(B.h,r,s.a.b.b,null)
case 3:s=q.a.bn(0,p)
if(s!=null)t.O.a(s).a.bb()
return B.P
case 2:case 4:s=q.a.q(0,p)
if(s==null)return B.u
return q.b7(s,a)}}}
A.bA.prototype={
bm(){var s,r,q=A.R([4,1],t.t)
for(s=0;s<3;++s){r=B.j[s]
q.push($.dE.a7(0,r)?1:0)}return new A.w(B.S,0,new Uint8Array(A.bl(q)),null)},
bj(a){var s,r
switch(a.a.a){case 0:s=a.c
s.toString
s=A.ee(A.fK(s))
break
case 1:s=a.r
s.toString
r=a.c
r.toString
s=A.ee(A.fJ(r,s))
break
default:s=A.P(A.M("Expected a key operation"))}return s},
b7(a,b){var s,r,q,p,o,n,m,l,k,j=null,i="The private key has been disposed",h="Expected a key on the same curve",g="otherPublicKey",f=b.f
f.toString
s=a.a
r=s.b.a
q=A.ef(f,r)
if(b.a===B.k){if(s.c===0)A.P(A.M(i))
if(q.a!==r)A.P(A.x(h,g))
return new A.w(B.h,0,s.b9(q),j)}p=b.y
if(p==null){f=b.w
f.toString
o=b.x
o.toString
n=b.e
m=t.L
m.a(o)
m.a(f)
if(s.c===0)A.P(A.M(i))
if(q.a!==r)A.P(A.x(h,g))
A.eV(n)
f=A.ch(f,"salt",j,j,!1)
return new A.w(B.h,0,s.b8(q,A.ch(o,"info",j,1024-2*r.e,!1),n,f).a,j)}f=b.w
f.toString
o=b.x
o.toString
n=b.e
m=t.L
m.a(p)
m.a(f)
m.a(o)
if(s.c===0)A.P(A.M(i))
if(q.a!==r)A.P(A.x(h,g))
A.eV(n)
l=A.i0(o,p,1024-2*r.e)
k=s.aL(q,l.a,n,A.ch(f,"salt",j,j,!1),l.b)
f=k.b
f.toString
return new A.w(B.h,0,k.a,f)}}
A.a4.prototype={
Y(){return"Operation."+this.b}}
A.U.prototype={
Y(){return"Status."+this.b}}
A.cE.prototype={
gj(a){return this.e}}
A.w.prototype={}
A.dk.prototype={
$2(a,b){return A.ch(t.L.a(a),b,null,this.a,!0)},
$S:16}
A.cn.prototype={
ao(a,b){var s=this,r=s.b,q=r.length,p=s.c,o=q+p.length,n=o+a.length,m=s.a,l=m.B(n),k=m.p(l,n)
B.b.F(k,0,r)
B.b.F(k,q,p)
B.b.F(k,o,a)
m.a._OSSL_PARAM_construct_octet_string(s.f+2*s.e,m.l("info"),l,n)
return s.aA(b)},
aA(a){var s=this.a,r=s.B(a)
if(A.d(s.a._EVP_KDF_derive(this.d,r,a,this.f))!==1)s.C()
return r}}
A.co.prototype={
$2(a,b){return a._EVP_KDF_free(b)},
$S:1}
A.cp.prototype={
$2(a,b){return a._EVP_KDF_CTX_free(b)},
$S:1}
A.dz.prototype={
$1(a){return B.p.bk(B.c.bo(A.d(a),16),2,"0")},
$S:17}
A.ay.prototype={
bb(){var s=this.c
if(s===0)return
this.a._EVP_PKEY_free(s)
this.c=0},
b9(a){return A.c1(this.a,new A.cA(this,a),t.G)},
aL(a,b,c,d,e){return A.c1(this.a,new A.cB(this,a,d,b,e,c),t.e)},
b8(a,b,c,d){return this.aL(a,b,c,d,null)},
ai(a,b){var s,r,q,p,o,n,m,l,k,j,i=this.c
if(i===0)throw A.b(A.M("The private key has been disposed"))
s=this.a
r=a.I(A.d(s._EVP_PKEY_CTX_new_from_pkey(0,i,0)),new A.cy())
if(A.d(s._EVP_PKEY_derive_init(r))!==1)a.C()
i=b.a
q=i.d
p=b.b
o=a.a4(p)
n=i===B.d
i=n?A.eZ(a,o,!1):A.dX(s,"_EVP_PKEY_new_raw_public_key_ex",[0,a.l(i.c),0,o,p.length],t.S)
m=a.I(i,new A.cz())
l=a.J(q)
k=a.B(q)
i=!0
if(A.d(s._EVP_PKEY_derive_set_peer(r,m))===1)if(A.d(s._EVP_PKEY_derive(r,k,l))===1)if(A.as(a.p(l,4)).getUint32(0,!0)===q)if(!n){j=a.B(q)
B.b.S(a.p(j,q),0,q,0)
i=A.d(s._CRYPTO_memcmp(k,j,q))===0}else i=!1
if(i){s._ERR_clear_error()
throw A.b(A.x("Invalid peer public key","otherPublicKey"))}return k}}
A.cx.prototype={
$1(a){var s=this.a,r=this.b,q=r===B.d,p=a.I(A.d(s._EVP_PKEY_CTX_new_from_name(0,a.l(q?"EC":r.c),0)),new A.cw()),o=a.J(0)
if(A.d(s._EVP_PKEY_keygen_init(p))===1)q=q&&A.d(s._EVP_PKEY_CTX_set_params(p,A.f0(a,!1)))!==1||A.d(s._EVP_PKEY_generate(p,o))!==1
else q=!0
if(q){s._EVP_PKEY_free(A.as(a.p(o,4)).getUint32(0,!0))
a.C()}return A.el(a,r,A.as(a.p(o,4)).getUint32(0,!0))},
$S:6}
A.cw.prototype={
$2(a,b){return a._EVP_PKEY_CTX_free(b)},
$S:1}
A.cv.prototype={
$1(a){var s=this,r=s.b,q=a.bl(s.a,r),p=s.c
return A.el(a,p,p===B.d?A.eZ(a,q,!0):A.dX(s.d,"_EVP_PKEY_new_raw_private_key_ex",[0,a.l(p.c),0,q,r],t.S))},
$S:6}
A.cA.prototype={
$1(a){var s=this.b
return new Uint8Array(A.bl(a.p(this.a.ai(a,s),s.a.d)))},
$S:18}
A.cB.prototype={
$1(a){var s,r,q,p,o,n,m,l,k,j,i=this,h=i.a,g=i.b,f=h.ai(a,g),e=A.fy(a,h.b,g)
h=i.c
s=i.e
r=i.f
q=e.a
p=q.l("key")
o=q.a
n=e.f
m=e.e
l=n+0*m
o._OSSL_PARAM_construct_octet_string(l,p,f,g.a.d)
g=n+m
o._OSSL_PARAM_construct_octet_string(g,q.l("salt"),q.a4(h),h.length)
if(s!=null){k=q.l("mode")
o._OSSL_PARAM_construct_int(n+2*m,k,q.J(A.d(o._dh_extract_only())))
o._OSSL_PARAM_construct_octet_string(l,p,e.aA(32),32)
o._OSSL_PARAM_construct_int(g,k,q.J(A.d(o._dh_expand_only())))
j=e.ao(s,r)}else j=null
h=new Uint8Array(A.bl(q.p(e.ao(i.d,r),r)))
return new A.bb(h,j==null?null:new Uint8Array(A.bl(q.p(j,r))))},
$S:19}
A.cy.prototype={
$2(a,b){return a._EVP_PKEY_CTX_free(b)},
$S:1}
A.cz.prototype={
$2(a,b){return a._EVP_PKEY_free(b)},
$S:1}
A.N.prototype={
I(a,b){t.aS.a(b)
if(a===0)this.C()
B.a.m(this.b,new A.cK(this,b,a))
return a},
B(a){var s,r,q=this
if(a<0||a>2147483647)q.C()
s=a===0?1:a
r=A.d(q.a._malloc(s))
if(r===0)q.C()
B.a.m(q.b,new A.cJ(q,r,a))
return r},
p(a,b){var s=t.Y.a(this.a.HEAPU8),r=s.BYTES_PER_ELEMENT,q=A.cD(a,a+b,B.c.ag(s.byteLength,r))
return J.fj(B.b.gaI(s),s.byteOffset+a*r,(q-a)*r)},
a4(a){var s=a.length,r=this.B(s)
B.b.F(this.p(r,s),0,a)
return r},
bl(a,b){var s=this.a4(t.L.a(a))
return s},
l(a){var s=a.length,r=s+1,q=this.B(r)
r=this.p(q,r)
B.b.F(r,0,new A.bx(a))
r.$flags&2&&A.ad(r)
if(!(s<r.length))return A.n(r,s)
r[s]=0
return q},
J(a){var s=this.B(4),r=A.as(this.p(s,4))
r.$flags&2&&A.ad(r,11)
r.setUint32(0,a,!0)
return s},
C(){this.a._ERR_clear_error()
throw A.b(A.M("OpenSSL could not complete the key operation"))}}
A.cK.prototype={
$0(){return this.b.$2(this.a.a,this.c)},
$S:0}
A.cJ.prototype={
$0(){var s=this.a.a,r=this.b
s._OPENSSL_cleanse(r,this.c)
s._free(r)},
$S:0}
A.cC.prototype={
$1(a){var s,r,q=this.a,p=A.d(q._EVP_KDF_fetch(0,a.l("HKDF-SHA256"),0))
if(p===0){q._ERR_clear_error()
return B.w}q._EVP_KDF_free(p)
q=A.fF(t.V)
for(s=0;s<3;++s){r=B.j[s]
if(A.fL(a,r))q.m(0,r)}return q},
$S:20}
A.dq.prototype={
$2(a,b){return a._EVP_PKEY_CTX_free(b)},
$S:1}
A.dv.prototype={
$1(a){A.O(a)
$.ae().onmessage=null
A.cf(A.aE(a.data))},
$S:7}
A.dg.prototype={
$1(a){var s,r,q,p,o,n,m,l,k=null,j=A.O(A.O(a).data),i=A.d(j.id),h=j,g=A.d(h.operation)
if(!(g>=0&&g<5))return A.n(B.q,g)
g=B.q[g]
s=A.d(h.handle)
r=A.dN(h.domain)
if(r!=null){q=t.Y
q.a(r.p)
q.a(r.g)
t.s.a(r.q)
A.dc(r.l)}if(A.dc(h.curve)==null)r=k
else{r=A.dc(h.curve)
r.toString
if(!(r>=0&&r<3))return A.n(B.j,r)
r=B.j[r]}q=A.d(h.length)
p=t.s
o=p.a(h.publicKey)
if(o==null)o=k
n=p.a(h.secret)
if(n==null)n=k
m=p.a(h.salt)
if(m==null)m=k
l=p.a(h.info)
if(l==null)l=k
h=p.a(h.secondInfo)
if(h==null)h=k
this.a.ba(i,new A.cE(g,s,r,q,o,n,m,l,h),A.i4())},
$S:7};(function aliases(){var s=J.a0.prototype
s.aN=s.i
s=A.e.prototype
s.af=s.ae})();(function installTearOffs(){var s=hunkHelpers._static_1,r=hunkHelpers._static_0,q=hunkHelpers._static_2
s(A,"hY","fU",3)
s(A,"hZ","fV",3)
s(A,"i_","fW",3)
r(A,"eU","hR",0)
q(A,"i4","hL",21)})();(function inheritance(){var s=hunkHelpers.mixin,r=hunkHelpers.inherit,q=hunkHelpers.inheritMany
r(A.j,null)
q(A.j,[A.dB,J.bD,A.b0,J.bs,A.m,A.e,A.cF,A.c,A.a1,A.y,A.a7,A.a9,A.c9,A.a5,A.cH,A.cu,A.aO,A.bd,A.a_,A.aT,A.cr,A.cS,A.da,A.L,A.c8,A.d8,A.d6,A.c4,A.G,A.c6,A.ai,A.r,A.c5,A.cc,A.cM,A.ca,A.cb,A.cT,A.bR,A.b2,A.cU,A.v,A.cd,A.bY,A.ct,A.cl,A.S,A.bB,A.b1,A.cE,A.w,A.cn,A.ay,A.N])
q(J.bD,[J.bF,J.aQ,J.aR,J.au,J.av,J.bH,J.at])
q(J.aR,[J.a0,J.q,A.a2,A.aW])
q(J.a0,[J.bT,J.b3,J.T])
r(J.bE,A.b0)
r(J.cq,J.q)
q(J.bH,[J.aP,J.bG])
q(A.m,[A.aw,A.W,A.bI,A.c0,A.bW,A.c7,A.bt,A.I,A.a8,A.c_,A.aA,A.by])
r(A.aB,A.e)
r(A.bx,A.aB)
r(A.aN,A.c)
r(A.K,A.aN)
q(A.K,[A.aU,A.b_])
r(A.ak,A.a9)
q(A.ak,[A.ba,A.bb])
q(A.a5,[A.aL,A.bc])
r(A.aM,A.aL)
r(A.aY,A.W)
q(A.a_,[A.bv,A.bw,A.bZ,A.dr,A.dt,A.cP,A.cO,A.dd,A.d2,A.dx,A.dy,A.dz,A.cx,A.cv,A.cA,A.cB,A.cC,A.dv,A.dg])
q(A.bZ,[A.bX,A.ar])
r(A.aS,A.aT)
q(A.bw,[A.ds,A.de,A.dj,A.d3,A.cs,A.dk,A.co,A.cp,A.cw,A.cy,A.cz,A.dq])
r(A.ax,A.a2)
q(A.aW,[A.bJ,A.u])
q(A.u,[A.b6,A.b8])
r(A.b7,A.b6)
r(A.aV,A.b7)
r(A.b9,A.b8)
r(A.C,A.b9)
q(A.aV,[A.bK,A.bL])
q(A.C,[A.bM,A.bN,A.bO,A.bP,A.bQ,A.aX,A.a3])
r(A.be,A.c7)
q(A.bv,[A.cQ,A.cR,A.d7,A.cV,A.cZ,A.cY,A.cX,A.cW,A.d1,A.d0,A.d_,A.cN,A.di,A.cK,A.cJ])
r(A.b4,A.c6)
r(A.b5,A.bc)
q(A.I,[A.aZ,A.bC])
q(A.S,[A.c2,A.c3,A.bS])
q(A.cT,[A.J,A.a4,A.U])
r(A.bA,A.b1)
s(A.aB,A.a7)
s(A.b6,A.e)
s(A.b7,A.y)
s(A.b8,A.e)
s(A.b9,A.y)})()
var v={G:typeof self!="undefined"?self:globalThis,typeUniverse:{eC:new Map(),tR:{},eT:{},tPV:{},sEA:[]},mangledGlobalNames:{a:"int",i:"double",ap:"num",z:"String",cg:"bool",v:"Null",f:"List",j:"Object",dD:"Map",k:"JSObject"},mangledNames:{},types:["~()","~(k,a)","~(@)","~(~())","v(@)","v()","ay(N)","v(k)","@(@)","@(@,z)","@(z)","v(~())","v(@,a6)","~(a,@)","v(j,a6)","~(j?,j?)","D(f<a>,z)","z(a)","D(N)","+first,second(D,D?)(N)","dH<J>(N)","~(a,w)"],interceptorsByTag:null,leafTags:null,arrayRti:Symbol("$ti"),rttc:{"2;":(a,b)=>c=>c instanceof A.ba&&a.b(c.a)&&b.b(c.b),"2;first,second":(a,b)=>c=>c instanceof A.bb&&a.b(c.a)&&b.b(c.b)}}
A.hc(v.typeUniverse,JSON.parse('{"T":"a0","bT":"a0","b3":"a0","it":"a2","bF":{"cg":[],"h":[]},"aQ":{"h":[]},"aR":{"k":[]},"a0":{"k":[]},"q":{"f":["1"],"k":[],"c":["1"]},"bE":{"b0":[]},"cq":{"q":["1"],"f":["1"],"k":[],"c":["1"]},"bH":{"i":[],"ap":[]},"aP":{"i":[],"a":[],"ap":[],"h":[]},"bG":{"i":[],"ap":[],"h":[]},"at":{"z":[],"h":[]},"aw":{"m":[]},"bx":{"e":["a"],"a7":["a"],"f":["a"],"c":["a"],"e.E":"a","a7.E":"a"},"aN":{"c":["1"]},"K":{"c":["1"]},"aU":{"K":["2"],"c":["2"],"K.E":"2"},"aB":{"e":["1"],"a7":["1"],"f":["1"],"c":["1"]},"b_":{"K":["1"],"c":["1"],"K.E":"1"},"ba":{"ak":[],"a9":[]},"bb":{"ak":[],"a9":[]},"aL":{"a5":["1"],"c":["1"]},"aM":{"aL":["1"],"a5":["1"],"c":["1"]},"aY":{"W":[],"m":[]},"bI":{"m":[]},"c0":{"m":[]},"bd":{"a6":[]},"a_":{"ag":[]},"bv":{"ag":[]},"bw":{"ag":[]},"bZ":{"ag":[]},"bX":{"ag":[]},"ar":{"ag":[]},"bW":{"m":[]},"aS":{"aT":["1","2"],"dD":["1","2"]},"ak":{"a9":[]},"a3":{"C":[],"D":[],"e":["a"],"u":["a"],"f":["a"],"B":["a"],"k":[],"c":["a"],"y":["a"],"h":[],"e.E":"a"},"a2":{"k":[],"h":[]},"ax":{"a2":[],"k":[],"h":[]},"aW":{"k":[]},"bJ":{"k":[],"h":[]},"u":{"B":["1"],"k":[]},"aV":{"e":["i"],"u":["i"],"f":["i"],"B":["i"],"k":[],"c":["i"],"y":["i"]},"C":{"e":["a"],"u":["a"],"f":["a"],"B":["a"],"k":[],"c":["a"],"y":["a"]},"bK":{"e":["i"],"u":["i"],"f":["i"],"B":["i"],"k":[],"c":["i"],"y":["i"],"h":[],"e.E":"i"},"bL":{"e":["i"],"u":["i"],"f":["i"],"B":["i"],"k":[],"c":["i"],"y":["i"],"h":[],"e.E":"i"},"bM":{"C":[],"e":["a"],"u":["a"],"f":["a"],"B":["a"],"k":[],"c":["a"],"y":["a"],"h":[],"e.E":"a"},"bN":{"C":[],"e":["a"],"u":["a"],"f":["a"],"B":["a"],"k":[],"c":["a"],"y":["a"],"h":[],"e.E":"a"},"bO":{"C":[],"e":["a"],"u":["a"],"f":["a"],"B":["a"],"k":[],"c":["a"],"y":["a"],"h":[],"e.E":"a"},"bP":{"C":[],"e":["a"],"u":["a"],"f":["a"],"B":["a"],"k":[],"c":["a"],"y":["a"],"h":[],"e.E":"a"},"bQ":{"C":[],"e":["a"],"u":["a"],"f":["a"],"B":["a"],"k":[],"c":["a"],"y":["a"],"h":[],"e.E":"a"},"aX":{"C":[],"e":["a"],"u":["a"],"f":["a"],"B":["a"],"k":[],"c":["a"],"y":["a"],"h":[],"e.E":"a"},"c7":{"m":[]},"be":{"W":[],"m":[]},"G":{"m":[]},"b4":{"c6":["1"]},"r":{"ah":["1"]},"b5":{"a5":["1"],"c":["1"]},"e":{"f":["1"],"c":["1"]},"aT":{"dD":["1","2"]},"a5":{"c":["1"]},"bc":{"a5":["1"],"c":["1"]},"i":{"ap":[]},"a":{"ap":[]},"f":{"c":["1"]},"dH":{"c":["1"]},"bt":{"m":[]},"W":{"m":[]},"I":{"m":[]},"aZ":{"m":[]},"bC":{"m":[]},"a8":{"m":[]},"c_":{"a8":[],"m":[]},"aA":{"m":[]},"by":{"m":[]},"bR":{"m":[]},"b2":{"m":[]},"cd":{"a6":[]},"fB":{"f":["a"],"c":["a"]},"D":{"f":["a"],"c":["a"]},"fS":{"f":["a"],"c":["a"]},"fz":{"f":["a"],"c":["a"]},"fQ":{"f":["a"],"c":["a"]},"fA":{"f":["a"],"c":["a"]},"fR":{"f":["a"],"c":["a"]},"fw":{"f":["i"],"c":["i"]},"fx":{"f":["i"],"c":["i"]},"c2":{"S":[]},"c3":{"S":[]},"bS":{"S":[]},"bA":{"b1":["S"],"b1.E":"S"}}'))
A.hb(v.typeUniverse,JSON.parse('{"aN":1,"aB":1,"u":1,"bc":1}'))
var u={c:"Error handler must accept one Object or one Object and a StackTrace as arguments, and return a value of the returned future's type"}
var t=(function rtii(){var s=A.bp
return{n:s("G"),V:s("J"),O:s("S"),C:s("m"),Z:s("ag"),k:s("c<i>"),W:s("c<@>"),c:s("c<a>"),f:s("q<j>"),U:s("q<z>"),b:s("q<@>"),t:s("q<a>"),u:s("q<~()>"),T:s("aQ"),m:s("k"),g:s("T"),D:s("B<@>"),j:s("f<@>"),L:s("f<a>"),h:s("ax"),E:s("C"),Y:s("a3"),P:s("v"),K:s("j"),p:s("ay"),J:s("iu"),d:s("+()"),e:s("+first,second(D,D?)"),q:s("dH<J>"),l:s("a6"),N:s("z"),R:s("h"),r:s("W"),G:s("D"),B:s("b3"),a:s("a8"),_:s("r<@>"),y:s("cg"),w:s("cg(j)"),i:s("i"),z:s("@"),x:s("@()"),v:s("@(j)"),Q:s("@(j,a6)"),S:s("a"),bc:s("ah<v>?"),aQ:s("k?"),s:s("a3?"),X:s("j?"),aD:s("z?"),F:s("ai<@,@>?"),c8:s("ca?"),cG:s("cg?"),I:s("i?"),a3:s("a?"),ae:s("ap?"),o:s("ap"),H:s("~"),M:s("~()"),aS:s("~(k,a)"),a0:s("~(a,w)"),A:s("~(a,@)")}})();(function constants(){var s=hunkHelpers.makeConstList
B.G=J.bD.prototype
B.a=J.q.prototype
B.c=J.aP.prototype
B.p=J.at.prototype
B.H=J.T.prototype
B.I=J.aR.prototype
B.b=A.a3.prototype
B.t=J.bT.prototype
B.l=J.b3.prototype
B.m=new A.cl()
B.n=function getTagFallback(o) {
  var s = Object.prototype.toString.call(o);
  return s.substring(8, s.length - 1);
}
B.x=function() {
  var toStringFunction = Object.prototype.toString;
  function getTag(o) {
    var s = toStringFunction.call(o);
    return s.substring(8, s.length - 1);
  }
  function getUnknownTag(object, tag) {
    if (/^HTML[A-Z].*Element$/.test(tag)) {
      var name = toStringFunction.call(object);
      if (name == "[object Object]") return null;
      return "HTMLElement";
    }
  }
  function getUnknownTagGenericBrowser(object, tag) {
    if (object instanceof HTMLElement) return "HTMLElement";
    return getUnknownTag(object, tag);
  }
  function prototypeForTag(tag) {
    if (typeof window == "undefined") return null;
    if (typeof window[tag] == "undefined") return null;
    var constructor = window[tag];
    if (typeof constructor != "function") return null;
    return constructor.prototype;
  }
  function discriminator(tag) { return null; }
  var isBrowser = typeof HTMLElement == "function";
  return {
    getTag: getTag,
    getUnknownTag: isBrowser ? getUnknownTagGenericBrowser : getUnknownTag,
    prototypeForTag: prototypeForTag,
    discriminator: discriminator };
}
B.C=function(getTagFallback) {
  return function(hooks) {
    if (typeof navigator != "object") return hooks;
    var userAgent = navigator.userAgent;
    if (typeof userAgent != "string") return hooks;
    if (userAgent.indexOf("DumpRenderTree") >= 0) return hooks;
    if (userAgent.indexOf("Chrome") >= 0) {
      function confirm(p) {
        return typeof window == "object" && window[p] && window[p].name == p;
      }
      if (confirm("Window") && confirm("HTMLElement")) return hooks;
    }
    hooks.getTag = getTagFallback;
  };
}
B.y=function(hooks) {
  if (typeof dartExperimentalFixupGetTag != "function") return hooks;
  hooks.getTag = dartExperimentalFixupGetTag(hooks.getTag);
}
B.B=function(hooks) {
  if (typeof navigator != "object") return hooks;
  var userAgent = navigator.userAgent;
  if (typeof userAgent != "string") return hooks;
  if (userAgent.indexOf("Firefox") == -1) return hooks;
  var getTag = hooks.getTag;
  var quickMap = {
    "BeforeUnloadEvent": "Event",
    "DataTransfer": "Clipboard",
    "GeoGeolocation": "Geolocation",
    "Location": "!Location",
    "WorkerMessageEvent": "MessageEvent",
    "XMLDocument": "!Document"};
  function getTagFirefox(o) {
    var tag = getTag(o);
    return quickMap[tag] || tag;
  }
  hooks.getTag = getTagFirefox;
}
B.A=function(hooks) {
  if (typeof navigator != "object") return hooks;
  var userAgent = navigator.userAgent;
  if (typeof userAgent != "string") return hooks;
  if (userAgent.indexOf("Trident/") == -1) return hooks;
  var getTag = hooks.getTag;
  var quickMap = {
    "BeforeUnloadEvent": "Event",
    "DataTransfer": "Clipboard",
    "HTMLDDElement": "HTMLElement",
    "HTMLDTElement": "HTMLElement",
    "HTMLPhraseElement": "HTMLElement",
    "Position": "Geoposition"
  };
  function getTagIE(o) {
    var tag = getTag(o);
    var newTag = quickMap[tag];
    if (newTag) return newTag;
    if (tag == "Object") {
      if (window.DataView && (o instanceof window.DataView)) return "DataView";
    }
    return tag;
  }
  function prototypeForTagIE(tag) {
    var constructor = window[tag];
    if (constructor == null) return null;
    return constructor.prototype;
  }
  hooks.getTag = getTagIE;
  hooks.prototypeForTag = prototypeForTagIE;
}
B.z=function(hooks) {
  var getTag = hooks.getTag;
  var prototypeForTag = hooks.prototypeForTag;
  function getTagFixed(o) {
    var tag = getTag(o);
    if (tag == "Document") {
      if (!!o.xmlVersion) return "!Document";
      return "!HTMLDocument";
    }
    return tag;
  }
  function prototypeForTagFixed(tag) {
    if (tag == "Document") return null;
    return prototypeForTag(tag);
  }
  hooks.getTag = getTagFixed;
  hooks.prototypeForTag = prototypeForTagFixed;
}
B.o=function(hooks) { return hooks; }

B.D=new A.bR()
B.e=new A.cF()
B.f=new A.cM()
B.i=new A.cd()
B.d=new A.J("P-256",32,65,2,"p256")
B.L=new A.a4(0,"generate")
B.M=new A.a4(1,"importKey")
B.r=new A.a4(2,"derive")
B.N=new A.a4(3,"close")
B.k=new A.a4(4,"sharedSecret")
B.q=s([B.L,B.M,B.r,B.N,B.k],A.bp("q<a4>"))
B.E=new A.J("X25519",32,32,0,"x25519")
B.F=new A.J("X448",56,56,1,"x448")
B.j=s([B.E,B.F,B.d],A.bp("q<J>"))
B.J=s([255,255,255,255,0,0,0,0,255,255,255,255,255,255,255,255,188,230,250,173,167,23,158,132,243,185,202,194,252,99,37,81],t.t)
B.X=new A.U(6,"failed")
B.u=new A.w(B.X,0,null,null)
B.U=new A.U(3,"missing")
B.O=new A.w(B.U,0,null,null)
B.h=new A.U(1,"ok")
B.P=new A.w(B.h,0,null,null)
B.V=new A.U(4,"integrity")
B.Q=new A.w(B.V,0,null,null)
B.T=new A.U(2,"unsupported")
B.v=new A.w(B.T,0,null,null)
B.W=new A.U(5,"invalid")
B.R=new A.w(B.W,0,null,null)
B.K={}
B.w=new A.aM(B.K,0,A.bp("aM<J>"))
B.S=new A.U(0,"ready")
B.Y=A.Q("ip")
B.Z=A.Q("iq")
B.a_=A.Q("fw")
B.a0=A.Q("fx")
B.a1=A.Q("fz")
B.a2=A.Q("fA")
B.a3=A.Q("fB")
B.a4=A.Q("j")
B.a5=A.Q("fQ")
B.a6=A.Q("fR")
B.a7=A.Q("fS")
B.a8=A.Q("D")})();(function staticFields(){$.d4=null
$.F=A.R([],t.f)
$.en=null
$.eb=null
$.ea=null
$.eY=null
$.eT=null
$.f2=null
$.dl=null
$.du=null
$.e2=null
$.d5=A.R([],A.bp("q<f<j>?>"))
$.aF=null
$.bm=null
$.bn=null
$.dT=!1
$.o=B.f
$.dF=null
$.dE=B.w})();(function lazyInitializers(){var s=hunkHelpers.lazyFinal
s($,"is","f5",()=>A.dn("_$dart_dartClosure"))
s($,"ir","e6",()=>A.dn("_$dart_dartClosure_dartJSInterop"))
s($,"iI","fg",()=>A.R([new J.bE()],A.bp("q<b0>")))
s($,"iw","f6",()=>A.X(A.cI({
toString:function(){return"$receiver$"}})))
s($,"ix","f7",()=>A.X(A.cI({$method$:null,
toString:function(){return"$receiver$"}})))
s($,"iy","f8",()=>A.X(A.cI(null)))
s($,"iz","f9",()=>A.X(function(){var $argumentsExpr$="$arguments$"
try{null.$method$($argumentsExpr$)}catch(r){return r.message}}()))
s($,"iC","fc",()=>A.X(A.cI(void 0)))
s($,"iD","fd",()=>A.X(function(){var $argumentsExpr$="$arguments$"
try{(void 0).$method$($argumentsExpr$)}catch(r){return r.message}}()))
s($,"iB","fb",()=>A.X(A.et(null)))
s($,"iA","fa",()=>A.X(function(){try{null.$method$}catch(r){return r.message}}()))
s($,"iF","ff",()=>A.X(A.et(void 0)))
s($,"iE","fe",()=>A.X(function(){try{(void 0).$method$}catch(r){return r.message}}()))
s($,"iG","e7",()=>A.fT())
s($,"iH","cj",()=>A.f_(B.a4))
s($,"iJ","ae",()=>A.il())})();(function nativeSupport(){!function(){var s=function(a){var m={}
m[a]=1
return Object.keys(hunkHelpers.convertToFastObject(m))[0]}
v.getIsolateTag=function(a){return s("___dart_"+a+v.isolateTag)}
var r="___dart_isolate_tags_"
var q=Object[r]||(Object[r]=Object.create(null))
var p="_ZxYxX"
for(var o=0;;o++){var n=s(p+"_"+o+"_")
if(!(n in q)){q[n]=1
v.isolateTag=n
break}}v.dispatchPropertyName=v.getIsolateTag("dispatch_record")}()
hunkHelpers.setOrUpdateInterceptorsByTag({SharedArrayBuffer:A.a2,ArrayBuffer:A.ax,ArrayBufferView:A.aW,DataView:A.bJ,Float32Array:A.bK,Float64Array:A.bL,Int16Array:A.bM,Int32Array:A.bN,Int8Array:A.bO,Uint16Array:A.bP,Uint32Array:A.bQ,Uint8ClampedArray:A.aX,CanvasPixelArray:A.aX,Uint8Array:A.a3})
hunkHelpers.setOrUpdateLeafTags({SharedArrayBuffer:true,ArrayBuffer:true,ArrayBufferView:false,DataView:true,Float32Array:true,Float64Array:true,Int16Array:true,Int32Array:true,Int8Array:true,Uint16Array:true,Uint32Array:true,Uint8ClampedArray:true,CanvasPixelArray:true,Uint8Array:false})
A.u.$nativeSuperclassTag="ArrayBufferView"
A.b6.$nativeSuperclassTag="ArrayBufferView"
A.b7.$nativeSuperclassTag="ArrayBufferView"
A.aV.$nativeSuperclassTag="ArrayBufferView"
A.b8.$nativeSuperclassTag="ArrayBufferView"
A.b9.$nativeSuperclassTag="ArrayBufferView"
A.C.$nativeSuperclassTag="ArrayBufferView"})()
Function.prototype.$1=function(a){return this(a)}
Function.prototype.$2=function(a,b){return this(a,b)}
Function.prototype.$0=function(){return this()}
Function.prototype.$3=function(a,b,c){return this(a,b,c)}
Function.prototype.$4=function(a,b,c,d){return this(a,b,c,d)}
Function.prototype.$5=function(a,b,c,d,e){return this(a,b,c,d,e)}
Function.prototype.$6=function(a,b,c,d,e,f){return this(a,b,c,d,e,f)}
convertAllToFastObject(w)
convertToFastObject($);(function(a){if(typeof document==="undefined"){a(null)
return}if(typeof document.currentScript!="undefined"){a(document.currentScript)
return}var s=document.scripts
function onLoad(b){for(var q=0;q<s.length;++q){s[q].removeEventListener("load",onLoad,false)}a(b.target)}for(var r=0;r<s.length;++r){s[r].addEventListener("load",onLoad,false)}})(function(a){v.currentScript=a
var s=A.ih
if(typeof dartMainRunner==="function"){dartMainRunner(s,[])}else{s([])}})})()