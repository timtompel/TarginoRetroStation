using System;
using System.Collections.Generic;
using System.ComponentModel;
using System.Diagnostics;
using System.Drawing;
using System.IO;
using System.IO.Compression;
using System.Reflection;
using System.Security.Cryptography;
using System.Text;
using System.Web.Script.Serialization;
using System.Windows.Forms;

[assembly: AssemblyTitle("Instalador TarginoRetroStation")]
[assembly: AssemblyDescription("Complemento visual para uma instalacao existente do Hydra")]
[assembly: AssemblyVersion("1.5.26.0")]
[assembly: AssemblyFileVersion("1.5.26.0")]
[assembly: AssemblyProduct("TarginoRetroStation")]
[assembly: AssemblyInformationalVersion("1.5.26")]
public class PackageFile { public string Path {get;set;} public string Sha256 {get;set;} }
public class PackageManifest { public string Version {get;set;} public PackageFile[] Files {get;set;} }
public class Installer : Form
{
    TextBox destination;
    CheckBox shortcut, migrate, bootstrapHydra, prepareRetroArch, downloadCores;
    Button browse, install, open;
    Label status;
    ProgressBar progress;
    BackgroundWorker worker;
    string installedRoot;
    static readonly JavaScriptSerializer Json = new JavaScriptSerializer();
    const string HydraSite="https://hydrafrontend.com/";
    const string HydraDownload="https://hydrafrontend.com/hydra.exe";
    const string RetroArchSetup="https://buildbot.libretro.com/stable/1.22.2/windows/x86_64/RetroArch-Win64-setup.exe";
    // Update this pin whenever the stable RetroArch URL/version changes.
    const string RetroArchSetupSha256="bb2b95329542d98d951bb381c0dd57e803d846242878895f12d374b87201c1c9";
    static readonly string Ps = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.System), @"WindowsPowerShell\v1.0\powershell.exe");
    [STAThread] public static int Main(string[] args)
    {
        if(args.Length == 3 && args[0] == "--apply-update") {
            try {
                int pid;
                if(!Int32.TryParse(args[2],out pid)||pid<=0)throw new Exception("Processo invalido.");
                try { using(var p=Process.GetProcessById(pid)) { if(!p.WaitForExit(60000))throw new Exception("O launcher ainda esta aberto. Atualizacao cancelada."); } }
                catch(ArgumentException) {}
                Install(args[1],true,true,null,false,false,false);
                StartFrontend(args[1]);return 0;
            } catch(Exception ex) {MessageBox.Show(ex.Message,"Atualizacao nao concluida",MessageBoxButtons.OK,MessageBoxIcon.Error);return 1;}
        }
        if(args.Length == 2 && (args[0] == "--extract-only" || args[0] == "--test-migrate")) {
            try { Install(args[1], false, args[0] == "--test-migrate", null,false,false,false); Console.WriteLine("INSTALL_OK"); return 0; }
            catch(Exception ex) { Console.Error.WriteLine(ex.ToString()); return 1; }
        }
        Application.EnableVisualStyles(); Application.SetCompatibleTextRenderingDefault(false);
        Application.Run(new Installer()); return 0;
    }
    Installer()
    {
        Text="Instalar Targino RetroStation 1.5.25";
        Size=new Size(760,590); MinimumSize=Size; MaximumSize=Size;
        Icon=Icon.ExtractAssociatedIcon(Assembly.GetExecutingAssembly().Location);
        StartPosition=FormStartPosition.CenterScreen; FormBorderStyle=FormBorderStyle.FixedDialog; MaximizeBox=false;
        BackColor=Color.FromArgb(13,18,28); ForeColor=Color.White; Font=new Font("Segoe UI",10);
        AddLabel("Targino RetroStation",26,22,660,44,23,Color.FromArgb(77,179,255));
        AddLabel("Instale o complemento na pasta onde o seu Hydra ja esta instalado.",28,80,660,28,11,Color.White);
        AddLabel("O pacote contem o launcher e pode preparar componentes opcionais.\r\nROMs e BIOS nunca sao baixadas pelo instalador.",28,116,690,52,10,Color.Silver);
        AddWebLink(this,"Site oficial do Hydra",HydraSite,28,166,230);
        AddWebLink(this,"Baixar hydra.exe",HydraDownload,280,166,300);
        AddLabel("Pasta do Hydra (deve conter hydra.exe)",28,187,630,24,10,Color.White);
        destination=new TextBox{Left=28,Top=215,Width=530,Text=Directory.Exists(@"D:\Games\hydra")?@"D:\Games\hydra":""};Controls.Add(destination);
        browse=new Button{Left=570,Top=213,Width=112,Height=31,Text="Procurar..."};Controls.Add(browse);
        browse.Click+=delegate{using(var dialog=new FolderBrowserDialog()){dialog.Description="Escolha a pasta do Hydra ja instalado";dialog.SelectedPath=destination.Text;if(dialog.ShowDialog(this)==DialogResult.OK)destination.Text=dialog.SelectedPath;}};
        shortcut=new CheckBox{Left=28,Top=264,Width=700,Height=25,Text="Criar atalho Targino RetroStation na area de trabalho",Checked=true};Controls.Add(shortcut);
        migrate=new CheckBox{Left=28,Top=294,Width=700,Height=25,Text="Reaproveitar e consolidar a instalacao antiga, sem duplicar as artes",Checked=true};Controls.Add(migrate);
        bootstrapHydra=new CheckBox{Left=28,Top=326,Width=700,Height=25,Text="Preparar o Hydra na primeira execucao (pode baixar emuladores oficiais)",Checked=false};Controls.Add(bootstrapHydra);
        prepareRetroArch=new CheckBox{Left=28,Top=358,Width=700,Height=25,Text="Baixar o instalador portatil oficial do RetroArch",Checked=false};Controls.Add(prepareRetroArch);
        downloadCores=new CheckBox{Left=28,Top=390,Width=700,Height=25,Text="Baixar somente os cores dos sistemas encontrados no Hydra",Checked=false};Controls.Add(downloadCores);
        progress=new ProgressBar{Left=28,Top=432,Width=704,Height=18};Controls.Add(progress);
        status=AddLabel("A instalacao atual do Hydra e os seus jogos serao preservados.",28,458,704,32,9,Color.Silver);
        install=new Button{Left=552,Top=510,Width=180,Height=35,Text="Instalar complemento",BackColor=Color.FromArgb(35,133,207),ForeColor=Color.White,FlatStyle=FlatStyle.Flat};Controls.Add(install);
        open=new Button{Left=362,Top=510,Width=180,Height=35,Text="Abrir launcher",Visible=false};Controls.Add(open);
        open.Click+=delegate{StartFrontend(installedRoot);Close();};
        install.Click+=delegate{BeginInstall();};
        FormClosing+=delegate(object sender,FormClosingEventArgs e){if(worker!=null&&worker.IsBusy)e.Cancel=true;};
    }
    Label AddLabel(string text,int x,int y,int w,int h,float size,Color color)
    {
        var label=new Label{Text=text,Left=x,Top=y,Width=w,Height=h,ForeColor=color,Font=new Font("Segoe UI",size, size>20?FontStyle.Bold:FontStyle.Regular)};Controls.Add(label);return label;
    }
    void BeginInstall()
    {
        string root=destination.Text.Trim();bool createShortcut=shortcut.Checked;bool usePrevious=migrate.Checked;bool bootstrap=bootstrapHydra.Checked;bool retroArch=prepareRetroArch.Checked;bool cores=downloadCores.Checked;
        try {ValidateRoot(root);}
        catch(FileNotFoundException){using(var help=CreateHydraHelp(root)){help.ShowDialog(this);}return;}
        catch(Exception ex){MessageBox.Show(this,ex.Message,"Pasta do Hydra",MessageBoxButtons.OK,MessageBoxIcon.Information);return;}
        destination.Enabled=browse.Enabled=shortcut.Enabled=migrate.Enabled=bootstrapHydra.Enabled=prepareRetroArch.Enabled=downloadCores.Enabled=install.Enabled=false;
        worker=new BackgroundWorker{WorkerReportsProgress=true};
        worker.DoWork+=delegate {Install(root,createShortcut,usePrevious,delegate(int percent,string text){worker.ReportProgress(percent,text);},bootstrap,retroArch,cores);};
        worker.ProgressChanged+=delegate(object sender,ProgressChangedEventArgs e){progress.Value=Math.Max(0,Math.Min(100,e.ProgressPercentage));status.Text=(string)e.UserState;};
        worker.RunWorkerCompleted+=delegate(object sender,RunWorkerCompletedEventArgs e){
            if(e.Error!=null){status.Text="A instalacao nao foi concluida.";MessageBox.Show(this,e.Error.Message,"Instalacao",MessageBoxButtons.OK,MessageBoxIcon.Error);destination.Enabled=browse.Enabled=shortcut.Enabled=migrate.Enabled=bootstrapHydra.Enabled=prepareRetroArch.Enabled=downloadCores.Enabled=install.Enabled=true;return;}
            installedRoot=Path.GetFullPath(root);progress.Value=100;status.Text="Instalado em "+Path.Combine(installedRoot,"TarginoRetroStation");install.Hide();
            open.Visible=true;var finish=new Button{Left=502,Top=401,Width=180,Height=35,Text="Concluir"};finish.Click+=delegate{Close();};Controls.Add(finish);
        };
        worker.RunWorkerAsync();
    }
    static void ValidateRoot(string root)
    {
        if(string.IsNullOrWhiteSpace(root))throw new Exception("Escolha a pasta do Hydra.");
        string full=Path.GetFullPath(root);
        if(!Directory.Exists(full))throw new Exception("A pasta selecionada nao existe.");
        string hydra=Path.Combine(full,"hydra.exe");
        if(!File.Exists(hydra))throw new FileNotFoundException("hydra.exe nao encontrado na pasta raiz selecionada. Baixe e instale o Hydra primeiro. Site: "+HydraSite+" Download: "+HydraDownload,hydra);
        using(var stream=File.OpenRead(hydra)){if(stream.ReadByte()!=77||stream.ReadByte()!=90)throw new Exception("O hydra.exe selecionado nao possui cabecalho de executavel Windows.");}
        if(!File.Exists(Ps))throw new Exception("Windows PowerShell nao encontrado. Ative o Windows PowerShell 5.1 no Windows antes de instalar.");
        if(!Environment.Is64BitOperatingSystem)throw new Exception("Este complemento requer Windows de 64 bits.");
    }
    static LinkLabel AddWebLink(Control parent,string text,string url,int x,int y,int width)
    {
        var link=new LinkLabel{Text=text,AccessibleName=text+": "+url,Left=x,Top=y,Width=width,Height=22,LinkColor=Color.FromArgb(100,195,255),ActiveLinkColor=Color.White};
        link.LinkClicked+=delegate{
            try{Process.Start(new ProcessStartInfo(url){UseShellExecute=true});}
            catch(Exception error){MessageBox.Show(parent,"Nao foi possivel abrir o navegador. Acesse: "+url+"\r\n"+error.Message,"Site oficial do Hydra",MessageBoxButtons.OK,MessageBoxIcon.Information);}
        };
        parent.Controls.Add(link);return link;
    }
    static Form CreateHydraHelp(string root)
    {
        var dialog=new Form{Text="Hydra nao encontrado",ClientSize=new Size(650,340),StartPosition=FormStartPosition.CenterParent,FormBorderStyle=FormBorderStyle.FixedDialog,MaximizeBox=false,MinimizeBox=false,Font=new Font("Segoe UI",10),BackColor=Color.FromArgb(13,18,28),ForeColor=Color.White};
        dialog.Controls.Add(new Label{Text="O TarginoRetroStation e um complemento: o Hydra nao vem no pacote.\r\nNao encontramos hydra.exe na pasta raiz selecionada:",Left=22,Top=18,Width=605,Height=52});
        dialog.Controls.Add(new TextBox{Text=root,ReadOnly=true,Left=22,Top=78,Width=605});
        AddWebLink(dialog,HydraSite,HydraSite,22,122,605);
        AddWebLink(dialog,HydraDownload,HydraDownload,22,154,605);
        dialog.Controls.Add(new Label{Text="Baixe e execute o Hydra nessa pasta para concluir a instalacao inicial.\r\nDepois volte ao instalador e clique em Instalar complemento.\r\nROMs e BIOS continuam por conta do usuario. Nada sera baixado\r\nou executado automaticamente por este instalador.",Left=22,Top=195,Width=605,Height=85});
        var close=new Button{Text="Voltar ao instalador",Left=430,Top=293,Width=197,Height=32,DialogResult=DialogResult.Cancel};
        dialog.Controls.Add(close);dialog.CancelButton=close;return dialog;
    }
    static string Hash(string path)
    {
        using(var sha=SHA256.Create())using(var stream=File.OpenRead(path))return BitConverter.ToString(sha.ComputeHash(stream)).Replace("-","").ToLowerInvariant();
    }
    static string ReadResource(string name)
    {
        using(var stream=Assembly.GetExecutingAssembly().GetManifestResourceStream(name))using(var reader=new StreamReader(stream,Encoding.UTF8))return reader.ReadToEnd();
    }
    static void Report(Action<int,string> report,int percent,string message){if(report!=null)report(percent,message);}
    static void Install(string root,bool createShortcut,bool migrate,Action<int,string> report,bool bootstrapHydra,bool prepareRetroArch,bool downloadCores)
    {
        ValidateRoot(root);root=Path.GetFullPath(root).TrimEnd(Path.DirectorySeparatorChar);
        var manifest=Json.Deserialize<PackageManifest>(ReadResource("hydra.manifest.json"));
        string addon=Path.Combine(root,"TarginoRetroStation");
        if(Directory.Exists(addon) && (File.GetAttributes(addon)&FileAttributes.ReparsePoint)!=0)throw new Exception("A pasta TarginoRetroStation e um link. Escolha uma instalacao com pasta local.");
        string backup=Path.Combine(addon,@"Backups\Instalador\"+DateTime.Now.ToString("yyyyMMdd-HHmmss-fff"));
        var migration=new LegacyMigration(root,migrate);
        migration.Begin();
        var written=new List<string>();var backed=new Dictionary<string,string>(StringComparer.OrdinalIgnoreCase);
        var preservedBrand=new HashSet<string>(StringComparer.OrdinalIgnoreCase);
        var expected=new Dictionary<string,string>(StringComparer.OrdinalIgnoreCase);
        foreach(var file in manifest.Files)expected.Add(file.Path.Replace('\\','/'),file.Sha256);
        try {
            using(var stream=Assembly.GetExecutingAssembly().GetManifestResourceStream("hydra.payload.zip"))
            using(var zip=new ZipArchive(stream,ZipArchiveMode.Read)) {
                int count=0;
                foreach(var entry in zip.Entries){
                    string entryName=entry.FullName.Replace('\\','/');
                    string destination=Path.GetFullPath(Path.Combine(root,entryName.Replace('/',Path.DirectorySeparatorChar)));
                    if(!destination.StartsWith(root+Path.DirectorySeparatorChar,StringComparison.OrdinalIgnoreCase))throw new Exception("Caminho invalido no pacote.");
                    if(!(entryName.StartsWith("TarginoRetroStation/",StringComparison.Ordinal)||entryName=="Abrir-TarginoRetroStation.cmd"))throw new Exception("O pacote tentou gravar fora do complemento.");
                    AtomicInstall.AssertLocalParents(root,destination);
                    string parent=Path.GetDirectoryName(destination);Directory.CreateDirectory(parent);
                    if(entryName.StartsWith("TarginoRetroStation/Marca/",StringComparison.Ordinal) && File.Exists(destination)){preservedBrand.Add(destination);continue;}
                    string expectedHash;
                    if(!expected.TryGetValue(entryName,out expectedHash))throw new Exception("Arquivo fora do manifesto: "+entryName);
                    if(File.Exists(destination)&&Hash(destination).Equals(expectedHash,StringComparison.OrdinalIgnoreCase))continue;
                    if(File.Exists(destination)){string copy=Path.Combine(backup,entryName.Replace('/',Path.DirectorySeparatorChar));AtomicInstall.AssertLocalParents(root,copy);Directory.CreateDirectory(Path.GetDirectoryName(copy));File.Copy(destination,copy,false);backed[destination]=copy;}
                    written.Add(destination);
                    using(var input=entry.Open())AtomicInstall.Write(input,destination,expectedHash);
                    count++;Report(report,5+count*55/Math.Max(1,zip.Entries.Count),"Instalando "+Path.GetFileName(destination));
                }
            }
            foreach(var file in manifest.Files){string path=Path.Combine(root,file.Path.Replace('/',Path.DirectorySeparatorChar));if(!preservedBrand.Contains(path)&&!Hash(path).Equals(file.Sha256,StringComparison.OrdinalIgnoreCase))throw new Exception("Arquivo nao passou na verificacao: "+file.Path);}
            migration.MergeAndReanchor();
            string obsolete=Path.Combine(addon,"hydra-media-transport.py");
            if(File.Exists(obsolete)&&Hash(obsolete)=="349cf501deddb0ba54c3638f562d43423cf01865162ffa891383d5f76de3b5d1"){
                string retired=Path.Combine(backup,@"Obsoletos\hydra-media-transport.py");
                AtomicInstall.AssertLocalParents(root,obsolete);AtomicInstall.AssertLocalParents(root,retired);
                Directory.CreateDirectory(Path.GetDirectoryName(retired));backed[obsolete]=retired;written.Add(obsolete);
                File.Move(obsolete,retired);
            }
            string data=Path.Combine(addon,"Dados");Directory.CreateDirectory(data);
            string layout=Path.Combine(data,"layout.json");
            if(!File.Exists(layout)){
                string template=File.ReadAllText(Path.Combine(data,"layout.template.json"),Encoding.UTF8);
                var settings=Json.Deserialize<Dictionary<string,object>>(template);
                foreach(string name in new[]{"BackgroundImage","AvatarImage"})if(settings.ContainsKey(name)&&settings[name]!=null)settings[name]=settings[name].ToString().Replace("{InstallDir}",root);
                File.WriteAllText(layout,Json.Serialize(settings),new UTF8Encoding(true));
            }
            Report(report,75,"Verificando dependencias do launcher...");
            var psi=new ProcessStartInfo(Ps,"-NoProfile -STA -ExecutionPolicy Bypass -File \""+Path.Combine(addon,"Verificar-Dependencias-Launcher.ps1")+"\" -FrontendDir \""+addon+"\""){UseShellExecute=false,CreateNoWindow=true,RedirectStandardOutput=true,WorkingDirectory=root};
            using(var process=Process.Start(psi)){string output=process.StandardOutput.ReadToEnd();process.WaitForExit();if(process.ExitCode!=0)throw new Exception("Dependencias: "+output);}
            Report(report,82,"Preparando componentes opcionais...");
            PrepareComponents(root,addon,bootstrapHydra,prepareRetroArch,downloadCores,report);
            File.WriteAllText(Path.Combine(data,"instalacao.json"),Json.Serialize(new{Version=manifest.Version,Installed=DateTime.Now.ToString("s"),Location=addon}),new UTF8Encoding(true));
            migration.Commit();
            if(createShortcut){Report(report,90,"Criando atalho...");CreateShortcut(root);}
            Report(report,100,"Complemento instalado. "+migration.Summary);
        } catch {
            if(migration.CleanupCommitted)throw;
            try{migration.RollbackChanges();}catch{}
            foreach(string file in written){try{if(backed.ContainsKey(file))File.Copy(backed[file],file,true);else File.Delete(file);}catch{}}
            try{migration.UndoRename();}catch{}
            throw;
        }
    }
    static readonly Dictionary<string,string> CoreMap=new Dictionary<string,string>(StringComparer.OrdinalIgnoreCase){
        {"3do","opera_libretro.dll"},{"arcade","fbneo_libretro.dll"},{"atari2600","stella_libretro.dll"},{"dreamcast","flycast_libretro.dll"},{"gameboy","mgba_libretro.dll"},{"gameboycolor","mgba_libretro.dll"},{"gamegear","genesis_plus_gx_libretro.dll"},{"gba","mgba_libretro.dll"},{"genesis","genesis_plus_gx_libretro.dll"},{"megacd","genesis_plus_gx_libretro.dll"},{"n64","mupen64plus_next_libretro.dll"},{"neogeo","geolith_libretro.dll"},{"nes","mesen_libretro.dll"},{"pce","mednafen_pce_libretro.dll"},{"ps2","pcsx2_libretro.dll"},{"psx","swanstation_libretro.dll"},{"saturn","mednafen_saturn_libretro.dll"},{"sms","gearsystem_libretro.dll"},{"snes","snes9x_libretro.dll"},{"gamecube","dolphin_libretro.dll"}
    };
    static readonly Dictionary<string,string> CoreAliases=new Dictionary<string,string>(StringComparer.OrdinalIgnoreCase){{"gb","gameboy"},{"gbc","gameboycolor"},{"ps1","psx"},{"playstation","psx"},{"megadrive","genesis"},{"sfc","snes"},{"super-nintendo","snes"},{"tg16","pce"}};
    static string CoreSystem(string value){string key=(value??"").Trim().Replace('_','-');string mapped;if(CoreMap.ContainsKey(key))return key;if(CoreAliases.TryGetValue(key,out mapped))return mapped;return null;}
    // Libretro P-256 signing key d28989b6af403a92 from RetroArch core_signing_keys.h.
    static readonly byte[] LibretroCoreSigningPublicKey=new byte[]{
        0x04,0xf5,0x34,0x74,0x8b,0x00,0x9c,0x94,0x2e,0xc7,0x6a,0x9a,0xda,0x57,0x86,0x6b,
        0x03,0xc4,0x76,0x8a,0xaa,0xbe,0xb6,0xc2,0x9d,0xe0,0x39,0xbd,0x12,0xc4,0x40,0x5c,
        0x15,0x64,0x45,0x4a,0x94,0xb2,0xfb,0xe9,0x4f,0xe8,0xae,0x48,0x60,0x6a,0x62,0x99,
        0x61,0x36,0x05,0x08,0xd0,0xb8,0x7b,0x37,0xe8,0xc7,0xd3,0x34,0x3c,0x6e,0xa1,0x5e,0x2b
    };
    static string FileSha256(string path){using(var sha=SHA256.Create())using(var stream=File.OpenRead(path))return BitConverter.ToString(sha.ComputeHash(stream)).Replace("-","").ToLowerInvariant();}
    static string DownloadComponentFile(string url,string destination,string expectedSha256){
        string temporary=destination+".download";if(File.Exists(temporary))File.Delete(temporary);
        try{
            using(var client=new System.Net.WebClient()){client.Headers["User-Agent"]="TarginoRetroStation installer";client.DownloadFile(url,temporary);}
            string hash=FileSha256(temporary);
            if(!String.IsNullOrEmpty(expectedSha256)&&!hash.Equals(expectedSha256,StringComparison.OrdinalIgnoreCase))throw new Exception("SHA-256 inesperado para o download: "+Path.GetFileName(destination));
            if(File.Exists(destination))File.Delete(destination);File.Move(temporary,destination);return hash;
        }finally{if(File.Exists(temporary))File.Delete(temporary);}
    }
    static void VerifyLibretroCoreSignature(string corePath,string coreName,string signaturePath){
        byte[] signature=File.ReadAllBytes(signaturePath);
        if(signature.Length<122||signature.Length>376||Encoding.ASCII.GetString(signature,0,8)!="RACSIG01")throw new Exception("Assinatura oficial ausente ou malformada para "+coreName+".");
        int nameLength=signature[56],signatureOffset=57+nameLength;
        if(nameLength==0||signature.Length!=signatureOffset+64||Encoding.ASCII.GetString(signature,57,nameLength)!=coreName)throw new Exception("Assinatura oficial nao corresponde ao core "+coreName+".");
        bool buildTimePresent=false;for(int i=16;i<24;i++)if(signature[i]!=0){buildTimePresent=true;break;}
        if(!buildTimePresent)throw new Exception("A assinatura oficial do core nao contem horario de build.");
        byte[] coreHash,keyHash;
        using(var sha=SHA256.Create()){
            using(var stream=File.OpenRead(corePath))coreHash=sha.ComputeHash(stream);
            keyHash=sha.ComputeHash(LibretroCoreSigningPublicKey);
            byte diff=0;for(int i=0;i<32;i++)diff|=(byte)(coreHash[i]^signature[24+i]);
            for(int i=0;i<8;i++)diff|=(byte)(keyHash[i]^signature[8+i]);
            if(diff!=0)throw new Exception("SHA-256 ou chave da assinatura nao confere para "+coreName+".");
            byte[] signedDigest=sha.ComputeHash(signature,0,signatureOffset);
            byte[] publicBlob=new byte[72];Buffer.BlockCopy(BitConverter.GetBytes(0x31534345u),0,publicBlob,0,4);Buffer.BlockCopy(BitConverter.GetBytes(32u),0,publicBlob,4,4);Buffer.BlockCopy(LibretroCoreSigningPublicKey,1,publicBlob,8,64);
            byte[] rawSignature=new byte[64];Buffer.BlockCopy(signature,signatureOffset,rawSignature,0,64);
            using(var key=System.Security.Cryptography.CngKey.Import(publicBlob,System.Security.Cryptography.CngKeyBlobFormat.EccPublicBlob))
            using(var verifier=new System.Security.Cryptography.ECDsaCng(key))if(!verifier.VerifyHash(signedDigest,rawSignature))throw new Exception("A assinatura criptografica do core e invalida: "+coreName+".");
        }
    }
    static void PrepareComponents(string root,string addon,bool bootstrap,bool prepareRetroArch,bool downloadCores,Action<int,string> report){
        string data=Path.Combine(addon,"Dados"),hydra=Path.Combine(root,"hydra.exe"),ra=Path.Combine(addon,"Sistemas","RetroArch"),downloads=Path.Combine(ra,"downloads"),coresDir=Path.Combine(ra,"cores");
        Directory.CreateDirectory(data);
        var systems=new List<string>();var missing=new List<string>();var hashes=new Dictionary<string,string>(StringComparer.OrdinalIgnoreCase);bool hydraBootstrapped=false;
        if(bootstrap && File.Exists(hydra) && !(Directory.Exists(Path.Combine(root,"roms"))&&Directory.Exists(Path.Combine(root,"cores")))){
            Process.Start(new ProcessStartInfo(hydra){WorkingDirectory=root,UseShellExecute=true});hydraBootstrapped=true;
            string marker=Path.Combine(data,"hydra-bootstrap.json");File.WriteAllText(marker,Json.Serialize(new{Launched=DateTime.Now.ToString("s"),HydraRoot=root}),new UTF8Encoding(true));
            for(int i=0;i<20;i++){if(Directory.Exists(Path.Combine(root,"roms"))&&Directory.Exists(Path.Combine(root,"cores")))break;System.Threading.Thread.Sleep(1000);}
        }
        string roms=Path.Combine(root,"roms");
        if(Directory.Exists(roms))foreach(string dir in Directory.GetDirectories(roms)){string id=CoreSystem(Path.GetFileName(dir));if(id!=null&&!systems.Contains(id))systems.Add(id);}
        if((prepareRetroArch||downloadCores)&&systems.Count>0)Directory.CreateDirectory(coresDir);
        System.Net.ServicePointManager.SecurityProtocol=System.Net.SecurityProtocolType.Tls12;
        if(prepareRetroArch){Directory.CreateDirectory(downloads);string setup=Path.Combine(downloads,"RetroArch-Win64-setup.exe");if(File.Exists(setup)){hashes["RetroArch-Win64-setup.exe"]=FileSha256(setup);if(!hashes["RetroArch-Win64-setup.exe"].Equals(RetroArchSetupSha256,StringComparison.OrdinalIgnoreCase))throw new Exception("O instalador do RetroArch nao passou pela verificacao SHA-256.");}else{Report(report,84,"Baixando instalador oficial do RetroArch...");hashes["RetroArch-Win64-setup.exe"]=DownloadComponentFile(RetroArchSetup,setup,RetroArchSetupSha256);}}
        if(downloadCores){Directory.CreateDirectory(downloads);foreach(string id in systems){string core=CoreMap[id],target=Path.Combine(coresDir,core);if(File.Exists(target)){continue;}string zip=Path.Combine(downloads,core+".zip"),signature=Path.Combine(downloads,core+".sig");string coreBase="https://buildbot.libretro.com/nightly/windows/x86_64/latest/";Report(report,85,"Baixando core "+id+"...");hashes[core+".zip"]=DownloadComponentFile(coreBase+core+".zip",zip,null);hashes[core+".sig"]=DownloadComponentFile(coreBase+core+".sig",signature,null);using(var archive=ZipFile.OpenRead(zip)){ZipArchiveEntry found=null;foreach(var entry in archive.Entries)if(string.Equals(entry.Name,core,StringComparison.OrdinalIgnoreCase)){if(found!=null)throw new Exception("O pacote do core "+id+" contem DLL duplicado.");found=entry;}if(found==null)throw new Exception("O pacote do core "+id+" nao contem "+core+".");string tempCore=Path.Combine(Path.GetTempPath(),"trs-core-"+Guid.NewGuid().ToString("N")+".dll");try{using(var input=found.Open())using(var output=File.Create(tempCore))input.CopyTo(output);VerifyLibretroCoreSignature(tempCore,core,signature);if(File.Exists(target))File.Delete(target);File.Move(tempCore,target);}finally{if(File.Exists(tempCore))File.Delete(tempCore);}}}}
        foreach(string id in systems)if(!File.Exists(Path.Combine(coresDir,CoreMap[id])))missing.Add(id);
        string components=Path.Combine(data,"componentes.json");File.WriteAllText(components,Json.Serialize(new{HydraPresent=File.Exists(hydra),HydraBootstrapped=hydraBootstrapped,RetroArchRoot=ra,RetroArchDownloaded=File.Exists(Path.Combine(downloads,"RetroArch-Win64-setup.exe")),RetroArchEnabled=File.Exists(Path.Combine(ra,"retroarch.exe")),Systems=systems,MissingCores=missing,DownloadedSha256=hashes,Updated=DateTime.Now.ToString("s")}),new UTF8Encoding(true));
    }
    static void CreateShortcut(string root)
    {
        Type type=Type.GetTypeFromProgID("WScript.Shell");if(type==null)return;
        dynamic shell=Activator.CreateInstance(type);
        dynamic link=shell.CreateShortcut(Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.DesktopDirectory),"Targino RetroStation.lnk"));
        link.TargetPath=Ps;link.Arguments="-NoProfile -STA -ExecutionPolicy Bypass -WindowStyle Hidden -File \""+Path.Combine(root,@"TarginoRetroStation\Launcher.ps1")+"\"";
        link.WorkingDirectory=root;link.Description="Targino RetroStation - complemento visual";link.IconLocation=Path.Combine(root,@"TarginoRetroStation\Launcher.ico")+",0";link.Save();
        string oldLink=Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.DesktopDirectory),"TarginoLauncher.lnk");
        if(File.Exists(oldLink)&&!Directory.Exists(Path.Combine(root,"TarginoLauncher"))){
            dynamic previous=shell.CreateShortcut(oldLink);
            string args=(string)previous.Arguments,oldScript=Path.Combine(root,@"TarginoLauncher\Launcher.ps1");
            if(args.IndexOf(oldScript,StringComparison.OrdinalIgnoreCase)>=0){
                string backup=Path.Combine(root,@"TarginoRetroStation\Backups\Atalhos\"+DateTime.Now.ToString("yyyyMMdd-HHmmss-fff"));
                Directory.CreateDirectory(backup);string copy=Path.Combine(backup,"TarginoLauncher.lnk");File.Copy(oldLink,copy,false);
                if(Hash(copy)==Hash(oldLink))File.Delete(oldLink);
            }
        }
    }
    static void StartFrontend(string root)
    {
        Process.Start(new ProcessStartInfo(Ps,"-NoProfile -STA -ExecutionPolicy Bypass -WindowStyle Hidden -File \""+Path.Combine(root,@"TarginoRetroStation\Launcher.ps1")+"\""){WorkingDirectory=root,UseShellExecute=true,WindowStyle=ProcessWindowStyle.Hidden});
    }
}
