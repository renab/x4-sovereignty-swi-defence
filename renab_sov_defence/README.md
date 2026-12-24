# Sector Sovereignty – SWI Defence Companion 0.11
By Renab • X4 8.00 • SW Interworlds 0.91 HF • Sector Sovereignty 1.11

**Live mode is on by default.** Restart X4 to load 0.11. Keep a pre-upgrade save. Live staffing and order execution still need in-game confirmation.

After five minutes clear of recent attacks, or immediately at audit if no recent attack was recorded, the companion asks X4 to fill missing engineer or defence posts on eligible NPC platforms. The native handler also fills a vacant manager post and leaves occupied posts alone. A request schedules a follow-up after about 150 simulated seconds. Unfilled posts have a 30-minute retry cooldown. Wrecks do not block staffing. X4's engineer decides when to request reconstruction. The companion waits for operational modules and both officers before requesting equipment. It never places a separate wreck reconstruction order.

## Installation and removal

Extract the single renab_sov_defence directory under X4 Foundations/extensions. Keep sector_sovereignty and starwarsmod_m1 installed and enabled. Restart X4 and check Extensions for the companion by Renab. The nested extensions/sector_sovereignty directory belongs inside the companion. Never merge it into the source mod.

To remove, disable the companion and restart, or remove only renab_sov_defence while X4 is closed. Existing native construction orders and stations can persist. Keep an earlier save for complete rollback.

## Controls

In md/renab_sov_defence.xml, Configure sets Controller.$diagnostic to false. Set it to true and restart for observation only. This affects every save loaded with the extension. Tick sets $interval to 1800s with a 60s minimum. One controller checks due times every five simulated seconds and processes one invited sector per tick. Loading schedules an audit within about 60 simulated seconds. New invitations get a 60s initialization delay.

Look for Sovereignty Defence in the upkeep log and [Renab] in debug output. A requested job still needs the normal NPC economy. Build-storage offers indicate demand and do not establish the sole reason for a delay. The mod neither funds orders nor supplies resources.

## Faction coverage in live mode

The existing invitation creates one station. Only the plan argument changes, using the installed SWI defence categories. The hook records both the original and selected plans. Existing stations keep their modules.

| Invited owner IDs | New plan |
|---|---|
| galempire, ascendancy, sienar | imperial_defence |
| sith | sith_outpost |
| newrepublic | nrl_def |
| corporate, kamino | csa_def |
| anoat | anoat_def |
| huttcartel | hutt_def |
| mandodw | man_def |
| hapes | hap_def |
| commerceguild, rendili, incom, transgalmeg, moncal, bountyhunters, miningguild, corellia, hoersh | arg_defence |

SWI's Sith defence plan includes production and storage. It is eligible only through the new-station registration. No existing factory is migrated. Owners without a defence category keep the original invitation layout. This includes Naboo, Black Sun and Rebel Alliance in the inspected build. Legacy Argon and Split plans are recognized. Unknown layouts, including unverified Terran and Boron variants, are skipped.

Equipment selection uses the station owner's native generator on actual plan entries. Only Hapan Argon discs and tubes use the matched reference groups. A missing or mixed-purpose generated fit blocks submission. An existing desired fit, uncertain damage, alternate partial fit or busy build storage defers the station. Empty modules on an otherwise fully equipped standard platform can be targeted. Partially filled groups and non-Hapan partial modules are preserved for manual verification. The imperial claim ring and legacy Split mounts accept empty-module requests but populated special groups require separate verification.

