#Запуск таймера
$watch = [System.Diagnostics.Stopwatch]::StartNew()
$watch.Start()

#Переменная с указанием типа VPN 
$Grops = 'PC'
#$Grops = 'RDS1'

#Переменная с указанием пользователя 
$User = 'd.maksimov'
$targetServers = "d-maksimov"

#Переменные для создания RDP файла
#Переменная с именем компа
$resWidth = 1920
$resHgt = 1080
$domain = "profit.local"


#Users_PC
if ( "PC" -eq $Grops  ) {
 
  #Подключение к удаленному ПК
  $session = New-PSSession -ComputerName $targetServers -Name sess1 
  #Выдача прав для подключения по RDP
  Invoke-Command -ComputerName $targetServers -ScriptBlock {
    $groupName = (Get-LocalGroup -SID "S-1-5-32-555").Name 
    $Us = $using:User
    Add-LocalGroupMember -Group $groupName  -Member $Us
  }
  invoke-command  -scriptblock { Get-LocalGroupMember -SID "S-1-5-32-555" } -Session $session 
  #if ( -eq $true){
  Write-Output "Права для компа $targetServers выданы"
  #}


  #Выдача прав AD  для удаленного подключения 
  #Группа для подключения к ПК 
  Add-AdGroupMember -Identity 'Access RDP to PersonalComputer' -Members $User
  #Группа для лимитного подключения к  RDS1
  Add-AdGroupMember -Identity 'Access RDP to RDS1 Limited' -Members $User
  #Группа для подключения к пк по RDP 
  Add-AdGroupMember -Identity 'VPN Middle access' -Members $User

  Write-Output "Права для удаленного подключения к PC выданы сотруднику $User "

  #Создание файла RDP 
  #Данные о файле RDP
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

  #Создание файла 
  forEach ($ts in $targetServers) {
    $out = @()
    $out += "full address:s:" + $ts
    $out += "screen mode id:i:1"
    $out += "desktopwidth:i:" + $resWidth
    $out += "desktopheight:i:" + $resHgt
    $out += "username:s:" + $domain + "\"
    $out += $hereString
    $outFileName = ".\" + $ts + ".rdp"
    $out | out-file $outFileName
    $destPath = "C:\Users\g.legutin\Desktop\RDP\RDP\"
    copy-item $outFileName $destPath  
  } 
  Write-Output "Файл RDP создался "

  #Архивирование файлафайлов для удаленки 
  Compress-Archive -Path "C:\Users\g.legutin\Desktop\RDP\RDP" -DestinationPath "C:\Users\g.legutin\Desktop\$targetServers.zip" -CompressionLevel Optimal

  Remove-Item -Path C:\Users\g.legutin\Desktop\RDP\RDP -Include *$targetServers.rdp* -Recurse

  Write-Output "Архив для удаленки создался"
}

#RDS1
if ( "RDS1" -eq $Grops ) {
  ##Группа для лимитного подключения к  RDS1
  Add-AdGroupMember -Identity 'Access RDP to RDS1 Limited' -Members $User

  #Удаленка с доступом к серверу RDS1
  Add-AdGroupMember -Identity 'VPN User access' -Members $User

  Write-Output "Доступ к RDS1 предоставлен сотруднику $User"
}

$Message = new-object Net.Mail.MailMessage 
$smtp = new-object Net.Mail.SmtpClient("smtp.pr-lg.ru", 25) 
$smtp.Credentials = New-Object System.Net.NetworkCredential("it.robot@pr-lg.ru", "oztYWYl6FNE"); 
$smtp.EnableSsl = $true 
$smtp.Timeout = 400000
$Message.From = "it.robot@pr-lg.ru" 
$str = $User + "@pr-lg.ru"
$Message.To.Add( $str ) 
$Message.Subject = "Удаленный доступ для $User "
$Message.Body = "Удаленный доступ предоставлен. Прикладываю необходимое программное обеспечение для домашнего ПК,так же в внутри Zip архива находится инструкция по настройке. Если будут вопросы обращаться в IT отдел."

if ( "RDS1" -eq $Grops ) {
  $Message.Attachments.Add( "C:\Users\g.legutin\Desktop\RDP\RDS.zip") 
}
if ( "PC" -eq $Grops  ) {
  $Message.Attachments.Add( "C:\Users\g.legutin\Desktop\$targetServers.zip") 
}
$smtp.Send($Message)

Write-Output "Письмо отправлено адресату на почту $str "

#Остановка таймера и вывод времени выполнения скрипта
$watch.Stop() 
Write-Host "Время выполнения скрипта $($watch.Elapsed)" 