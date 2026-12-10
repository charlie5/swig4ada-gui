with
     ahven.Framework;


package swig4ada_GUI_Tests.saved_Options
is
   type Test is new ahven.Framework.test_Case with null record;

   overriding
   procedure initialize (T : in out Test);

   overriding
   procedure set_Up     (T : in out Test);

   overriding
   procedure tear_Down  (T : in out Test);


end swig4ada_GUI_Tests.saved_Options;
