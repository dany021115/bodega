// psprobe.exe
// Hosts Windows PowerShell as the signed programs in Autodesk's installer do, and has it do what they do: read a file's
// attributes and permissions and change them, on a file of its own. Exit 0 and "OK" when every line is right.
using System;
using System.Collections.ObjectModel;
using System.IO;
using System.Management.Automation;
using System.Management.Automation.Runspaces;

class PsProbe
{
    static int failures;

    static void Check(bool ok, string what)
    {
        Console.WriteLine((ok ? "ok:   " : "FAIL: ") + what);
        if (!ok) failures++;
    }

    static string Run(Runspace runspace, string script)
    {
        using (PowerShell shell = PowerShell.Create())
        {
            shell.Runspace = runspace;
            shell.AddScript(script);
            Collection<PSObject> output = shell.Invoke();
            foreach (ErrorRecord error in shell.Streams.Error) Console.WriteLine("      " + error);
            if (shell.HadErrors || output.Count == 0) return "";
            return Convert.ToString(output[output.Count - 1]);
        }
    }

    static int Main()
    {
        string file = Path.Combine(Path.GetTempPath(), "psprobe.txt");
        try
        {
            File.WriteAllText(file, "x");
            string name = typeof(PowerShell).Assembly.FullName;
            Check(name.Contains("Version=3.0.0.0") && name.Contains("PublicKeyToken=31bf3856ad364e35"), name);
            using (Runspace runspace = RunspaceFactory.CreateRunspace())
            {
                runspace.Open();
                runspace.SessionStateProxy.SetVariable("file", file);
                string version = Run(runspace, "$PSVersionTable.PSVersion.ToString()");
                Check(version == "5.1.14409.1005", "PowerShell " + version);
                Check(Run(runspace, "(Get-Item -LiteralPath $file).Length") == "1", "Get-Item reads a file");
                Check(Run(runspace, "Set-ItemProperty -LiteralPath $file -Name IsReadOnly -Value $true; (Get-Item -LiteralPath $file).IsReadOnly") == "True",
                    "Set-ItemProperty changes an attribute");
                Run(runspace, "Set-ItemProperty -LiteralPath $file -Name IsReadOnly -Value $false; 1");
                Check(Run(runspace, "(Get-Acl -LiteralPath $file).GetType().FullName") == "System.Security.AccessControl.FileSecurity",
                    "Get-Acl reads permissions");
                Check(Run(runspace,
                    "$acl = Get-Acl -LiteralPath $file;" +
                    "$users = New-Object System.Security.Principal.SecurityIdentifier 'S-1-5-32-545';" +
                    "$acl.AddAccessRule((New-Object System.Security.AccessControl.FileSystemAccessRule $users, 'Modify', 'Allow'));" +
                    "Set-Acl -LiteralPath $file -AclObject $acl; 'done'") == "done", "Set-Acl writes permissions");
            }
        }
        catch (Exception error)
        {
            Check(false, error.ToString());
        }
        try { File.Delete(file); } catch (IOException) { } catch (UnauthorizedAccessException) { }
        Console.WriteLine(failures == 0 ? "OK" : "FAIL: " + failures + " checks failed");
        return failures == 0 ? 0 : 1;
    }
}
