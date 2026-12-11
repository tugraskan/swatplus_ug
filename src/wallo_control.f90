      subroutine wallo_control (ipod)
      
      use water_allocation_module
      use hydrograph_module
      use constituent_mass_module
      use maximum_data_module
      
      implicit none 

      integer, intent (inout) :: ipod       !point of diversion number
      integer :: ipou                       !place of use number
      integer :: ipous                      !counter for place of use number
      integer :: ipods                      !counter for point of diversion
      integer :: ipoud = 0                  !place of use counter for each POD
      integer :: ipodu = 0                  !point of diversion counter for each POU
      integer :: ipor = 0                   !point of receiving object number
      type (hyd_output) :: osrc_avail        !daily outside source water and constituent mass
      real :: unmet = 0.                    !m3     |duty of the place of use that is still not met
      
      !! keep the day's outside-source hydrograph while individual withdrawals use outflo_om
      osrc_avail = hz
      if (pod(ipod)%typ == "osrc") osrc_avail = outflo_om

      !! withdraw from POD for each POU
      do ipous = 1, pod(ipod)%pous
        ipou = pod(ipod)%pou(ipous)%num
        ipods = pod(ipod)%pou(ipous)%pod_num
        if (pou(ipou)%pod(ipods)%wdraw_cur < pou(ipou)%pod(ipods)%wdraw_max * 86400.) then
          wallo_comp = "n"
          call wallo_withdraw (ipod, ipou, ipods, osrc_avail)
        else
          !! annual limit reached - finish this POD so backup and delivery can proceed
          pou(ipou)%pod(ipods)%fin = "y"
        end if
      end do
        
      !! check if all PODs are finished for each POU
      do ipous = 1, pod(ipod)%pous
        ipou = pod(ipod)%pou(ipous)%num
        pou(ipou)%fin = "y"
        do ipodu = 1, pou(ipou)%pods
          if (pou(ipou)%pod(ipodu)%fin == "n") then
            pou(ipou)%fin = "n"
            exit
          end if
        end do
      end do

      !! check if compensation is needed for unmet duty
      do ipou = 1, db_mx%wallo_pou
        if (pou(ipou)%fin == "y") then
          !! if total delivery is less than total duty, then check each POD for compensation
          do ipodu = 1, pou(ipou)%pods
            !! stop when the duty is met (small tolerance for rounding)
            unmet = poud_met(ipou)%duty_tot%duty - poud_met(ipou)%duty_tot%deliv
            if (unmet <= 1.e-4 * poud_met(ipou)%duty_tot%duty) exit
            if (pou(ipou)%pod(ipodu)%comp == "y") then
              if (pou(ipou)%pod(ipodu)%wdraw_cur < pou(ipou)%pod(ipodu)%wdraw_max * 86400.) then
                wallo_comp = "y"
                !! withdraw from the compensating POD, not the POD that called this subroutine
                call wallo_withdraw (pou(ipou)%pod(ipodu)%num, ipou, ipodu, osrc_avail)
              end if
            end if
          end do
        end if
      end do
      
      !! deliver to POUs and PORs
      do ipou = 1, db_mx%wallo_pou
        if (pou(ipou)%fin == "y") then
          !! only deliver once each day - this loop runs again for every other POD
          pou(ipou)%fin = "d"
          !! deliver water to POU
          call wallo_pou_deliv (ipou)
            
          !! return to receiving objects and update water and constituent mass
          call wallo_return (ipou)
        end if
      end do
      
      return
      end subroutine wallo_control