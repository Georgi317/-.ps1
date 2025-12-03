

Add-Type -AssemblyName System.Windows.Forms

$form = New-Object System.Windows.Forms.Form
$form.Text = "Connection Form"
$form.Size = New-Object System.Drawing.Size(300, 300)

$labelLogin = New-Object System.Windows.Forms.Label
$labelLogin.Text = "Логин:"
$labelLogin.Location = New-Object System.Drawing.Point(10, 20)
$form.Controls.Add($labelLogin)

$textboxLogin = New-Object System.Windows.Forms.TextBox
$textboxLogin.Location = New-Object System.Drawing.Point(10, 40)
$form.Controls.Add($textboxLogin)

$labelComputerName = New-Object System.Windows.Forms.Label
$labelComputerName.Text = "Имя компьютера:"
$labelComputerName.Location = New-Object System.Drawing.Point(10, 70)
$form.Controls.Add($labelComputerName)

$textboxComputerName = New-Object System.Windows.Forms.TextBox
$textboxComputerName.Location = New-Object System.Drawing.Point(10, 90)
$form.Controls.Add($textboxComputerName)

$labelConnectionType = New-Object System.Windows.Forms.Label
$labelConnectionType.Text = "Выберите тип подключения:"
$labelConnectionType.Location = New-Object System.Drawing.Point(10, 120)
$form.Controls.Add($labelConnectionType)

$comboConnectionType = New-Object System.Windows.Forms.ComboBox
$comboConnectionType.Location = New-Object System.Drawing.Point(10, 140)
$comboConnectionType.Items.Add("PC")
$comboConnectionType.Items.Add("RDS1")
$form.Controls.Add($comboConnectionType)

$buttonSubmit = New-Object System.Windows.Forms.Button
$buttonSubmit.Text = "Выполнить"
$buttonSubmit.Location = New-Object System.Drawing.Point(10, 180)
$buttonSubmit.Add_Click({
    $login = $textboxLogin.Text
    $computerName = $textboxComputerName.Text
    $connectionType = $comboConnectionType.SelectedItem

    if (-not $login -or -not $computerName -or -not $connectionType) {
      [System.Windows.Forms.MessageBox]::Show("Please fill in all fields", "Warning")
    }
    else {
      # Запуск таймера
      $watch = [System.Diagnostics.Stopwatch]::StartNew()
      $watch.Start()

      # Переменные
      $Grops = $connectionType
      $User = $login.Split('@')[0]  # Извлечение имени пользователя
      $targetServers = $computerName
      $resWidth = 1920
      $resHgt = 1080
      $domain = "profit.local"  #Указать имя домена

      # Users_PC
      if ($Grops -eq "PC") {
        $session = New-PSSession -ComputerName $targetServers -Name sess1
        Invoke-Command -ComputerName $targetServers -ScriptBlock {
          $groupName = (Get-LocalGroup -SID "S-1-5-32-555").Name
          $Us = $using:User
          Add-LocalGroupMember -Group $groupName -Member $Us
        }
        Invoke-Command -ScriptBlock { Get-LocalGroupMember -SID "S-1-5-32-555" } -Session $session
        Write-Output "Права для компа $targetServers выданы"

        # Выдача прав AD
        #Указать название групп в AD
        Add-AdGroupMember -Identity 'Access RDP to PersonalComputer' -Members $User
        Add-AdGroupMember -Identity 'Access RDP to RDS1 Limited' -Members $User
        Add-AdGroupMember -Identity 'VPN Middle access' -Members $User
        Write-Output "Права для удаленного подключения к PC выданы сотруднику $User"

        # Создание файла RDP
        $hereString = @"
audiomode:i:2
authentication level:i:1
autoreconnection enabled:i:1
bitmapcachepersistenable:i:1
compression:i:1
disable cursor setting:i:0
disable full window drag:i:1
disable menu anims:i:1
disable themes:i:1
disable wallpaper:i:1
displayconnectionbar:i:1
keyboardhook:i:2
redirectclipboard:i:1
redirectcomports:i:0
redirectdrives:i:0
redirectprinters:i:0
redirectsmartcards:i:0
session bpp:i:16
prompt for credentials:i:0
promptcredentialonce:i:1
"@

        forEach ($ts in $targetServers) {
          $out = @()
          $out += "full address:s:" + $ts
          $out += "screen mode id:i:1"
          $out += "desktopwidth:i:" + $resWidth
          $out += "desktopheight:i:" + $resHgt
          $out += "username:s:" + $domain + "\"
          $out += $hereString
          $outFileName = ".\" + $ts + ".rdp"
          $out | Out-File $outFileName
          #Путь где будет создаваться файл
          $destPath = "C:\Users\g.legutin\Desktop\RDP\RDP\"
          Copy-Item $outFileName $destPath
        }
        Write-Output "Файл RDP создался"

        # Архивирование файла
        Compress-Archive -Path "C:\Users\g.legutin\Desktop\RDP\RDP" -DestinationPath "C:\Users\g.legutin\Desktop\$targetServers.zip" -CompressionLevel Optimal
        Remove-Item -Path "C:\Users\g.legutin\Desktop\RDP\RDP\*"
        Write-Output "Архив для удаленки создался"
      }

      # RDS1
      if ($Grops -eq "RDS1") {
        Add-AdGroupMember -Identity 'Access RDP to RDS1 Limited' -Members $User
        Add-AdGroupMember -Identity 'VPN User access' -Members $User
        Write-Output "Доступ к RDS1 предоставлен сотруднику $User"
      }

      # Отправка письма
      #Необходимо указать свои данные почтового сервера и кто будет отправлять письма
      $Message = New-Object Net.Mail.MailMessage
      $smtp = New-Object Net.Mail.SmtpClient("smtp.pr-lg.ru", 25)
      $smtp.Credentials = New-Object System.Net.NetworkCredential("it.robot@pr-lg.ru", "oztYWYl6FNE")
      $smtp.EnableSsl = $true
      $smtp.Timeout = 400000
      $Message.From = "it.robot@pr-lg.ru"
      $str = $User + "@pr-lg.ru"
      $Message.To.Add($str)
      $Message.Subject = "Удаленный доступ для $User"
      $Message.Body = "Удаленный доступ предоставлен. Прикладываю необходимое программное обеспечение для домашнего ПК,так же в внутри Zip архива находится инструкция по настройке. Если будут вопросы обращаться в IT отдел."
      #Пути к файлам чтобы отправлять адресатам о том что доступ к VPN есть. 
      if ($Grops -eq "RDS1") {
        $Message.Attachments.Add("C:\Users\g.legutin\Desktop\RDP\RDS.zip")
      }
      if ($Grops -eq "PC") {
        $Message.Attachments.Add("C:\Users\g.legutin\Desktop\$targetServers.zip")
      }
      $smtp.Send($Message)
      Write-Output "Письмо отправлено адресату на почту $str"

      # Остановка таймера и вывод времени выполнения скрипта
      $watch.Stop()
      Write-Host "Время выполнения скрипта $($watch.Elapsed)"
    }
  })

$form.Controls.Add($buttonSubmit)
$form.Add_Shown({ $form.Activate() })
[void]$form.ShowDialog()