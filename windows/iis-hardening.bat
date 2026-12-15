@echo off
rem =====================================================================
rem Chan truy cap file/thu muc nhay cam cua LMS tren IIS (vd [domain]/.git/config).
rem Cach dung (cmd Run as Administrator):
rem     iis-hardening.bat "<Ten site trong IIS>" [http://domain-hoac-localhost]
rem - Ghi vao applicationHost.config (/commit:apphost), KHONG sua web.config trong source.
rem - Chay lai nhieu lan khong sao (muc da co se bao loi "duplicate" va duoc bo qua).
rem - Tham so 2 (tuy chon): URL site de kiem tra bang curl sau khi ap dung.
rem =====================================================================
setlocal EnableDelayedExpansion
set "SITE=%~1"
set "URL=%~2"
if "%SITE%"=="" ( echo Cach dung: %~nx0 "Ten site" [http://localhost] & exit /b 1 )
set "APPCMD=%windir%\system32\inetsrv\appcmd.exe"
if not exist "%APPCMD%" ( echo [LOI] Khong thay appcmd.exe - may chua cai IIS? & exit /b 1 )
"%APPCMD%" list site /name:"%SITE%" >nul || ( echo [LOI] Khong co site "%SITE%" trong IIS. & exit /b 1 )

rem An toan: luu applicationHost.config truoc khi sua
"%APPCMD%" add backup "before-lms-hardening-%RANDOM%" >nul && echo [OK] Da backup applicationHost.config

rem 1. Doan duong dan bi an (khop dung ten mot doan URL, khong phan biet hoa thuong) -> 404
for %%S in (.git .svn .hg .github .gitlab .idea .vscode .env .gitignore .gitattributes .gitmodules .editorconfig .DS_Store vendor node_modules composer.json composer.lock package.json package-lock.json npm-shrinkwrap.json yarn.lock Gruntfile.js phpunit.xml phpunit.xml.dist phpcs.xml.dist behat.yml.dist config-dist.php environment.xml thirdpartylibs.xml upgrade.txt README.md README.txt readme_moodle.txt) do (
    "%APPCMD%" set config "%SITE%" -section:system.webServer/security/requestFiltering /+"hiddenSegments.[segment='%%S']" /commit:apphost >nul 2>&1
)
echo [OK] Da them hiddenSegments.

rem 2. Tat liet ke thu muc
"%APPCMD%" set config "%SITE%" -section:system.webServer/directoryBrowse /enabled:"False" /commit:apphost >nul && echo [OK] Tat directory browsing.

rem 3. An header Server (IIS 10+) va X-Powered-By
"%APPCMD%" set config "%SITE%" -section:system.webServer/security/requestFiltering /removeServerHeader:"True" /commit:apphost >nul 2>&1 && echo [OK] An header Server.
"%APPCMD%" set config "%SITE%" -section:system.webServer/httpProtocol /-"customHeaders.[name='X-Powered-By']" /commit:apphost >nul 2>&1
echo [OK] Bo header X-Powered-By (neu co). Nho dat expose_php = Off trong php.ini.

if "%URL%"=="" ( echo. & echo Xong. Kiem tra: %~nx0 "%SITE%" http://domain  ^(hoac curl ^<domain^>/.git/config phai ra 404^) & exit /b 0 )

where curl >nul 2>&1 || ( echo [CANH BAO] Khong co curl.exe de kiem tra. & exit /b 0 )
echo.
set "FAIL=0"
for %%P in (/.git/config /.git/HEAD /.env /composer.json /vendor/autoload.php /config-dist.php /README.txt) do (
    for /f %%C in ('curl -s -o NUL -w "%%{http_code}" "%URL%%%P"') do (
        if "%%C"=="200" ( echo [LOI] %%P -^> %%C & set "FAIL=1" ) else ( echo [OK]  %%P -^> %%C )
    )
)
for /f %%C in ('curl -s -o NUL -w "%%{http_code}" "%URL%/login/index.php"') do echo [INFO] /login/index.php -^> %%C ^(phai la 200^)
if "!FAIL!"=="1" ( echo. & echo KET QUA: CHUA DAT & exit /b 1 )
echo. & echo KET QUA: DAT
exit /b 0
