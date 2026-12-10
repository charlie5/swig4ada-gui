with
     GNAT.OS_Lib,

     ada.Directories,
     ada.environment_Variables,
     ada.Strings.fixed;


package body swig4ada_GUI_Tests
is
   use ada.Directories;


   function scratch_Folder return String
   is
      use
           GNAT.OS_Lib,
           ada.Strings,
           ada.Strings.fixed;

      Process : constant String := trim (pid_to_Integer (current_process_Id)'Image, Left);
   begin
      return ada.environment_Variables.Value ("TMPDIR", Default => "/tmp") & "/swig4ada_gui_tests-" & Process;
   end scratch_Folder;



   procedure make_scratch_Folder
   is
   begin
      rid_scratch_Folder;
      create_Path (scratch_Folder);
   end make_scratch_Folder;



   procedure rid_scratch_Folder
   is
   begin
      if exists (scratch_Folder)
      then
         delete_Tree (scratch_Folder);
      end if;
   end rid_scratch_Folder;


end swig4ada_GUI_Tests;
