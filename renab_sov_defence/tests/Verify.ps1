param([string]$Game='D:\SteamLibrary\steamapps\common\X4 Foundations')
$ErrorActionPreference='Stop'
$root=Split-Path $PSScriptRoot
$r=Join-Path ([IO.Path]::GetTempPath()) ('renab-'+[guid]::NewGuid())
function Read-X4CatalogFiles($folder,$label,$pattern) {
    foreach($cat in Get-ChildItem -LiteralPath $folder -Filter '*.cat' | Where-Object Name -Match '^(ext_|subst_)?\d+\.cat$' | Sort-Object Name) {
        $stream=[IO.File]::OpenRead([IO.Path]::ChangeExtension($cat.FullName,'.dat'))
        try {
            [long]$offset=0
            foreach($line in [IO.File]::ReadLines($cat.FullName)) {
                if($line -notmatch '^(.+) (\d+) \d+ \S+$'){throw "Invalid record $line"}
                $path=$Matches[1]
                $size=[int]$Matches[2]
                if($path -match $pattern) {
                    $dest=Join-Path $r "$label/$path"
                    $null=[IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($dest))
                    $stream.Position=$offset
                    $bytes=[byte[]]::new($size)
                    $stream.ReadExactly($bytes,0,$size)
                    [IO.File]::WriteAllBytes($dest,$bytes)
                }
                $offset+=$size
            }
        } finally {$stream.Dispose()}
    }
}
$sov=Join-Path $Game extensions/sector_sovereignty
$swi=Join-Path $Game extensions/starwarsmod_m1
if((Get-Content "$Game/version.dat" -First 1) -ne '800' -or
    (Get-Content "$sov/content.xml" -Raw) -notmatch 'version="111"' -or
    (Get-Content "$swi/content.xml" -Raw) -notmatch 'version="091"'){throw 'Unverified versions'}
Read-X4CatalogFiles $Game base '^(md/.*\.xsd|libraries/.*\.xsd|libraries/constructionplans.xml|md/finalisestations.xml|md/inituniverse.xml|aiscripts/engineer.ai.xml)$'
Read-X4CatalogFiles $sov sov '^md/acquire_sector.xml$'
Read-X4CatalogFiles $swi swi '^(assets/structures/defence/defence_(arg|imp)_(tube|disc)_01.xml|libraries/(constructionplans|stations|stationgroups|factions).xml)$'
$ErrorActionPreference='Stop'
$schema=[System.Xml.Schema.XmlSchemaSet]::new()
$schema.XmlResolver=[System.Xml.XmlUrlResolver]::new()
$null=$schema.Add($null,"$r\base\md\md.xsd")
$schema.Compile()
[xml]$md=Get-Content -Raw $root/md/renab_sov_defence.xml
$md.Schemas=$schema
$md.Validate($null)
'md valid'
[xml]$src=Get-Content -Raw "$r\sov\md\acquire_sector.xml"
[xml]$diff=Get-Content -Raw $root/extensions/sector_sovereignty/md/acquire_sector.xml
$nodes=$src.SelectNodes($diff.diff.add.sel)
if($nodes.Count -ne 1){throw "hook mismatch"}
$n=$nodes[0]
$spawn=$n.ParentNode.PreviousSibling
if($spawn.LocalName -ne 'create_station' -or $spawn.GetAttribute('name') -ne '$newStation' -or $spawn.constructionplan -ne '$pending.$constructionPlan' -or $spawn.state -ne 'componentstate.operational'){throw 'Spawn changed'}
$attr=$src.SelectNodes($diff.diff.replace.sel)
if($attr.Count -ne 1){throw "Plan hook mismatch"}
$attr[0].Value=$diff.diff.replace.InnerText
foreach($el in $diff.diff.add.ChildNodes){$n=$n.ParentNode.InsertAfter($src.ImportNode($el,$true),$n)}
$src.Schemas=$schema
$src.Validate($null)
'patched source valid'
[xml]$plan=Get-Content -Raw "$r/base/libraries/constructionplans.xml"
$entries=$plan.SelectNodes("//plan[@id='arg_defence']/entry")
$shape=$md.SelectSingleNode("//set_value[@name='$('$shape')']").exact
if($shape -ne ('[macro.'+($entries.macro -join ', macro.')+']')){throw 'Plan mismatch'}
[xml]$patch=Get-Content -Raw "$r/swi/libraries/constructionplans.xml"
$mods=$patch.diff.ChildNodes | Where-Object {$_.sel -match 'arg_defence'}
if(@($mods).Count -ne 1 -or $mods.sel -notmatch '/@name$'){throw 'SWI changed Argon plan'}
$native=Get-Content -Raw "$r/base/md/finalisestations.xml"
if($native -notmatch 'add_build_to_expand_station object="\$Station.buildstorage"'){throw 'Native path changed'}
foreach($family in 'arg','imp'){foreach($kind in 'tube','disc'){
    [xml]$mounts=Get-Content -Raw "$r/swi/assets/structures/defence/defence_${family}_${kind}_01.xml"
    foreach($item in $md.SelectNodes('//create_loadout/groups/*')){
        $tag=$item.Name.TrimEnd('s')
        $slots=@($mounts.SelectNodes('//connections/connection') | Where-Object {$_.group -and $_.group.Trim() -eq $item.group -and ($_.tags -split ' ') -contains $tag})
        if($slots.Count -ne [int]$item.exact){throw "Slot mismatch $kind $tag"}
    }
}
}
if($md.SelectNodes('//apply_loadout[@object] | //create_station | //create_module | //add_money | //add_ware').Count -or $md.SelectNodes('//add_build_to_expand_station').Count -ne 1){throw 'Unsafe actions'}
'Plan, native path, SWI slots and action checks passed'



[xml]$stations=Get-Content -Raw "$r/swi/libraries/stations.xml"
[xml]$groups=Get-Content -Raw "$r/swi/libraries/stationgroups.xml"
[xml]$factions=Get-Content -Raw "$r/swi/libraries/factions.xml"
$rules=@{}
$shapes=@{}
foreach($node in $md.SelectNodes('//set_value')){
    if($node.name -match '^global\.\$RenabPlans\.\{faction\.(\w+)\}$'){$rules[$Matches[1]]=$node.exact.Trim("'")}
    if($node.name -match '^\$shapes\.\{.\$(\w+).\}$'){$shapes[$Matches[1]]=$node.exact}
}
$count=0
foreach($station in $stations.SelectNodes("//station[category/@tags='defence']")){
    $group=$station.group
    $id=if($group -eq 'defence_arg'){'arg_defence'}else{$groups.SelectSingleNode("//group[@name='$group']/select").constructionplan}
    if($id -ne 'arg_defence'){
        $modules=$patch.SelectNodes("//plan[@id='$id']/entry")
        if(!$modules.Count -or $shapes[$id] -ne ('[macro.'+($modules.macro -join ', macro.')+']')){throw "Shape mismatch $id"}
    }
    foreach($owner in ($station.category.faction.Trim('[]') -split ',\s*')){
        if(!$factions.SelectSingleNode("//faction[@id='$owner']") -or $rules[$owner] -ne $id){throw "Rule mismatch $owner"}
        $count++
    }
}
if($count -ne 20 -or $rules.Count -ne $count){throw 'Faction coverage changed'}
if(!$md.SelectSingleNode('//generate_loadout[@faction="$owner"]') -or !$md.SelectSingleNode('//add_build_to_expand_station/ancestor::do_else/preceding-sibling::do_elseif[@value="$dry"]')){throw 'Missing owner generation or dry guard'}
"Matched all $count SWI faction rules"
[xml]$init=Get-Content -Raw "$r/base/md/inituniverse.xml"
[xml]$engineer=Get-Content -Raw "$r/base/aiscripts/engineer.ai.xml"
$nativeCue=$init.SelectSingleNode("//cue[@name='ReplaceStationControlEntities']")
$signals=$md.SelectNodes('//signal_objects')
if($signals.Count -ne 1 -or $signals[0].param2 -ne '$st' -or
   $signals[0].param -ne $nativeCue.conditions.event_object_signalled.param -or
   $signals[0].GetAttribute('object') -ne 'player.galaxy' -or
   $nativeCue.actions.set_value.exact -ne 'event.param2'){throw 'Staffing signal mismatch'}
foreach($role in 'CreateDefenceControlEntity','CreateEngineerEntity','CreateTradeManagerEntity'){
    if(!$nativeCue.SelectSingleNode("actions/include_actions[@ref='$role']") -or
       !$init.SelectSingleNode("//library[@name='$role']//do_if[contains(@value,'.exists') and starts-with(@value,'not ')]")){throw "Vacancy guard changed for $role"}
}
if(!$engineer.SelectSingleNode('//add_build_to_expand_station[@constructionplan="$Defensible.plannedconstruction.sequence"]')){throw 'Engineer path changed'}
if(!$signals[0].SelectSingleNode('ancestor::do_else/preceding-sibling::do_if[@value="$dry"]') -or
   !$md.SelectSingleNode('//add_build_to_expand_station/ancestor::do_elseif[contains(@value,"$st.engineer.exists") and contains(@value,"not $wrecks")]')){throw 'Missing staffing or rebuild guard'}
'Verified native staffing signal, vacancy checks and engineer rebuild path'


